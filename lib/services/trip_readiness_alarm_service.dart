import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../connection/all_apis.dart';
import '../model/trip.dart';

/// Top-level background notification response handler for flutter_local_notifications.
@pragma('vm:entry-point')
void onDidReceiveReadinessBackgroundNotificationResponse(
  NotificationResponse response,
) {
  TripReadinessAlarmService().handleNotificationResponse(
    response,
    isBackground: true,
  );
}

/// FP-1 WP-H / FP-1C G3 & G3-R (B1, R1–R6): Pre-trip readiness alarm service (D-27, O-14, O-17 driver alarm sync).
/// Schedules local alarms at T-60 (3 rings: T-60, T-60+2m, T-60+4m — «جاهز / مش هقدر»)
/// and the start ring at T-30: rings like a call with one button «ابدأ التحرك», which starts the
/// trip and opens the map to the first stop (the app shell does the start, never this service).
/// Trips are assigned by operations in advance, so there is no accept / decline here: declining
/// is the T-60 «مش هقدر», which alerts operations (Fix Brief D-27).
/// Reschedules/cancels on DP-2 push events and trip list refreshes. Works with no network.
class TripReadinessAlarmService {
  static final TripReadinessAlarmService _instance =
      TripReadinessAlarmService._internal();
  factory TripReadinessAlarmService() => _instance;
  TripReadinessAlarmService._internal();

  /// Predefined captain decline reasons for the T-60 «مش هقدر» sheet (listed for owner confirmation).
  static const List<String> predefinedDeclineReasons = [
    'ظرف صحي',
    'عطل بالمركبة',
    'ظرف طارئ',
    'سبب آخر',
  ];

  static const String _prefsKeyPrefix = 'beepgo_trip_readiness_state_';
  static const String _trackedIdsPrefsKey =
      'beepgo_trip_readiness_tracked_ids';

  FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();
  FlutterLocalNotificationsPlugin get notificationsPlugin =>
      _notificationsPlugin;

  bool _initialized = false;
  bool get isInitialized => _initialized;
  bool _tzInitialized = false;

  AllApis? _apiService;
  String? _authToken;
  int? _currentDriverId;
  int? get currentDriverId => _currentDriverId;

  int? _activeOngoingTripId;
  int? get activeOngoingTripId => _activeOngoingTripId;

  /// Injectable clock for deterministic testing of T-60, T-60+2, T-60+4, T-60+6, and T-30 windows.
  DateTime Function() clock = DateTime.now;

  // Track scheduled notification IDs by trip ID for unit testing & sync
  final Map<int, List<int>> _scheduledNotificationIdsByTrip = {};
  Map<int, List<int>> get scheduledNotificationIdsByTrip =>
      Map.unmodifiable(_scheduledNotificationIdsByTrip);

  // R2: Persisted set of trip IDs that have alarms scheduled across app restarts
  final Set<int> _persistedTrackedTripIds = {};
  bool _trackedIdsLoadedFromPrefs = false;

  // Per-trip local readiness state mirror (backed by SharedPreferences)
  // { tripId: { 'trip_id': int, 'scheduled_start': String, 'status': String, 'reason': String?, 'rings_count': int, 'sync_pending': bool } }
  final Map<int, Map<String, dynamic>> _tripReadinessStates = {};
  final Map<int, Timer> _noResponseTimersByTrip = {};
  bool _isRetryingPendingSyncs = false;

  // UI / navigation callbacks wired by the app shell (main.dart)
  void Function(int tripId)? onDeclineReasonRequested;
  void Function(int tripId)? onReadinessChoiceRequested;
  /// Start ring «ابدأ التحرك» pressed: the app starts the trip and opens the map to the first stop.
  void Function(int tripId)? onOpenTripForMovementRequested;
  /// Start ring body tapped: the app shows the same «ابدأ التحرك» prompt inside the app.
  void Function(int tripId)? onStartPromptRequested;

  /// The start ring sounds this many minutes before the trip (the start window opens then too).
  static const int startRingMinutesBefore = 30;
  static const String startRingChannelId = 'beepgo_trip_start_ring';
  void Function(int? documentId, String? documentName, String? reason)?
      onDocumentUpdateFromNotificationRequested;
  void Function(NotificationResponse response)? onAppNotificationResponse;

  // R1: Pending cold-start notification response captured from getNotificationAppLaunchDetails()
  NotificationResponse? _pendingLaunchResponse;
  NotificationResponse? get pendingLaunchResponse => _pendingLaunchResponse;

  // Pending actions queued if a notification action arrives before UI callbacks attach
  int? _pendingDeclineTripId;
  int? get pendingDeclineTripId => _pendingDeclineTripId;
  int? _pendingReadinessChoiceTripId;
  int? get pendingReadinessChoiceTripId => _pendingReadinessChoiceTripId;
  int? _pendingMovementTripId;
  int? get pendingMovementTripId => _pendingMovementTripId;
  int? _pendingStartPromptTripId;
  int? get pendingStartPromptTripId => _pendingStartPromptTripId;

  int? consumePendingStartPromptTripId() {
    final id = _pendingStartPromptTripId;
    _pendingStartPromptTripId = null;
    return id;
  }

  /// True while the captain hasn't answered the T-60 readiness call for this trip.
  bool isReadinessPending(int tripId) =>
      (_tripReadinessStates[tripId]?['status'] ?? 'pending') == 'pending';

  /// R1: Store cold-start launch notification response to be processed once session & UI callbacks are ready.
  void storePendingLaunchResponse(NotificationResponse? response) {
    _pendingLaunchResponse = response;
  }

  /// R1: Process the stored cold-start notification response at most once.
  /// If the user is not logged in (or API token is not set), drops the response without executing it.
  Future<bool> consumeAndHandlePendingLaunchResponse({
    bool? isLoggedIn,
  }) async {
    final launchResponse = _pendingLaunchResponse;
    _pendingLaunchResponse = null;
    if (launchResponse == null) {
      return false;
    }

    final hasValidSession = (isLoggedIn ?? true) &&
        _apiService != null &&
        _authToken != null &&
        _authToken!.trim().isNotEmpty;
    if (!hasValidSession) {
      return false;
    }

    await handleNotificationResponse(launchResponse, isBackground: false);
    return true;
  }

  int? consumePendingDeclineTripId() {
    final id = _pendingDeclineTripId;
    _pendingDeclineTripId = null;
    return id;
  }

  int? consumePendingReadinessChoiceTripId() {
    final id = _pendingReadinessChoiceTripId;
    _pendingReadinessChoiceTripId = null;
    return id;
  }

  int? consumePendingMovementTripId() {
    final id = _pendingMovementTripId;
    _pendingMovementTripId = null;
    return id;
  }

  void setApiService(AllApis apiService, String token, {int? driverId}) {
    _apiService = apiService;
    _authToken = token;
    if (driverId != null) {
      _currentDriverId = driverId;
    }
  }

  void clearAuth() {
    _apiService = null;
    _authToken = null;
    _currentDriverId = null;
  }

  /// Clear all persisted `beepgo_trip_readiness_state_*` keys from SharedPreferences
  /// and in-memory readiness state on sign-out so stale syncs do not accumulate.
  Future<void> clearPersistedReadinessStates() async {
    _tripReadinessStates.clear();
    _persistedTrackedTripIds.clear();
    _trackedIdsLoadedFromPrefs = false;
    final prefs = await _safeGetPrefs();
    if (prefs == null) return;
    try {
      final keysToRemove = prefs
          .getKeys()
          .where((k) => k.startsWith(_prefsKeyPrefix) || k == _trackedIdsPrefsKey)
          .toList();
      for (final key in keysToRemove) {
        await prefs.remove(key);
      }
    } catch (_) {}
  }

  void _ensureTimeZones() {
    if (!_tzInitialized) {
      tz.initializeTimeZones();
      try {
        tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
      } catch (_) {}
      _tzInitialized = true;
    }
  }

  Future<SharedPreferences?> _safeGetPrefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  /// R2: Lazily load persisted tracked trip IDs from SharedPreferences.
  Future<Set<int>> _loadTrackedTripIds() async {
    if (!_trackedIdsLoadedFromPrefs) {
      _trackedIdsLoadedFromPrefs = true;
      final prefs = await _safeGetPrefs();
      if (prefs != null) {
        try {
          final storedList = prefs.getStringList(_trackedIdsPrefsKey);
          if (storedList != null) {
            for (final rawId in storedList) {
              final parsed = int.tryParse(rawId.trim());
              if (parsed != null) {
                _persistedTrackedTripIds.add(parsed);
              }
            }
          }
          for (final key in prefs.getKeys()) {
            if (key.startsWith(_prefsKeyPrefix)) {
              final suffix = key.substring(_prefsKeyPrefix.length);
              final parsed = int.tryParse(suffix);
              if (parsed != null) {
                _persistedTrackedTripIds.add(parsed);
              }
            }
          }
        } catch (_) {}
      }
    }
    return <int>{
      ..._persistedTrackedTripIds,
      ..._scheduledNotificationIdsByTrip.keys,
    };
  }

  /// R2: Persist current tracked trip IDs to SharedPreferences.
  Future<void> _saveTrackedTripIds() async {
    final prefs = await _safeGetPrefs();
    if (prefs == null) return;
    try {
      if (_persistedTrackedTripIds.isEmpty) {
        await prefs.remove(_trackedIdsPrefsKey);
      } else {
        final sortedIds = _persistedTrackedTripIds.toList()..sort();
        await prefs.setStringList(
          _trackedIdsPrefsKey,
          sortedIds.map((id) => id.toString()).toList(),
        );
      }
    } catch (_) {}
  }

  Future<void> initialize({
    FlutterLocalNotificationsPlugin? plugin,
    void Function(NotificationResponse)? onNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
        onBackgroundNotificationResponse,
    bool forceReinitialize = false,
  }) async {
    if (plugin != null) {
      _notificationsPlugin = plugin;
    }
    if (onNotificationResponse != null) {
      onAppNotificationResponse = onNotificationResponse;
    }
    if (_initialized && !forceReinitialize) return;

    _ensureTimeZones();

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/launcher_icon');
    const InitializationSettings initSettings =
        InitializationSettings(android: androidSettings);

    await _notificationsPlugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        handleNotificationResponse(response, isBackground: false);
      },
      onDidReceiveBackgroundNotificationResponse:
          onBackgroundNotificationResponse ??
              onDidReceiveReadinessBackgroundNotificationResponse,
    );

    // Create high-importance alarm notification channels
    const AndroidNotificationChannel t60Channel = AndroidNotificationChannel(
      'beepgo_trip_readiness_t60',
      'جاهزية الرحلة (T-60)',
      description: 'تنبيهات الجاهزية قبل بدء الرحلة بساعة',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
    );

    const AndroidNotificationChannel t15Channel = AndroidNotificationChannel(
      startRingChannelId,
      'بدء التحرك',
      description:
          'رنة بدء التحرك قبل موعد الرحلة بـ 30 دقيقة (ابدأ التحرك يبدأ الرحلة ويفتح الخريطة)',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
    );

    try {
      final androidPlugin = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(t60Channel);
        await androidPlugin.createNotificationChannel(t15Channel);
      }
    } catch (_) {
      // Safe no-op in test fakes without Android platform implementation
    }

    _initialized = true;
  }

  /// Unified dispatcher for readiness (`readiness_t60:{id}`, `movement_t15:{id}`),
  /// document update (`document_update_requested`), and existing app notification payloads.
  Future<void> handleNotificationResponse(
    NotificationResponse response, {
    bool isBackground = false,
  }) async {
    final rawPayload = response.payload?.trim() ?? '';
    final actionId = response.actionId?.trim() ?? '';

    if (rawPayload.startsWith('readiness_t60:')) {
      final idPart =
          rawPayload.substring('readiness_t60:'.length).split(':').first;
      final tripId = int.tryParse(idPart);
      if (tripId == null) return;

      if (actionId == 'action_ready') {
        await cancelT60Rings(tripId);
        await respondReadiness(tripId, 'confirmed', ringsCount: 1);
      } else if (actionId == 'action_unable') {
        await cancelT60Rings(tripId);
        _pendingDeclineTripId = tripId;
        if (onDeclineReasonRequested != null) {
          onDeclineReasonRequested!(tripId);
        }
      } else if (actionId.isEmpty) {
        // R6: A body tap cancels nothing and sends nothing; opens a 2-button choice dialog («جاهز» / «مش هقدر»).
        _pendingReadinessChoiceTripId = tripId;
        if (onReadinessChoiceRequested != null) {
          onReadinessChoiceRequested!(tripId);
        }
      }
      return;
    }

    // start ring (T-30; builds before 15 Dec scheduled it at T-15 as movement_t15)
    final String? startPrefix = rawPayload.startsWith('movement_start:')
        ? 'movement_start:'
        : (rawPayload.startsWith('movement_t15:') ? 'movement_t15:' : null);
    if (startPrefix != null) {
      final idPart = rawPayload.substring(startPrefix.length).split(':').first;
      final tripId = int.tryParse(idPart);
      if (tripId == null) return;

      await _cancelNotificationIds(tripId, [tripId * 10 + 5]);
      if (actionId == 'action_start_movement') {
        // «ابدأ التحرك»: the app starts the trip and opens the map to the first stop
        _pendingMovementTripId = tripId;
        if (onOpenTripForMovementRequested != null) {
          onOpenTripForMovementRequested!(tripId);
        }
      } else {
        // body tap: the same one-button prompt inside the app
        _pendingStartPromptTripId = tripId;
        if (onStartPromptRequested != null) {
          onStartPromptRequested!(tripId);
        }
      }
      return;
    }

    if (rawPayload.startsWith('document_update_requested:')) {
      final idPart =
          rawPayload.substring('document_update_requested:'.length).trim();
      final docId = int.tryParse(idPart);
      if (onDocumentUpdateFromNotificationRequested != null) {
        onDocumentUpdateFromNotificationRequested!(docId, null, null);
        return;
      }
    } else if (rawPayload.startsWith('{') && rawPayload.endsWith('}')) {
      try {
        final decoded = jsonDecode(rawPayload);
        if (decoded is Map &&
            decoded['type']?.toString() == 'document_update_requested') {
          final docId = int.tryParse(
            (decoded['document_id'] ?? decoded['related_id'] ?? '').toString(),
          );
          final docName = decoded['document_name']?.toString();
          final reason = decoded['reason']?.toString();
          if (onDocumentUpdateFromNotificationRequested != null) {
            onDocumentUpdateFromNotificationRequested!(docId, docName, reason);
            return;
          }
        }
      } catch (_) {}
    }

    if (onAppNotificationResponse != null) {
      onAppNotificationResponse!(response);
    }
  }

  /// Submit a decline reason from the «مش هقدر» reason sheet.
  /// Cancels remaining rings and sends `respondReadiness(tripId, 'declined', reason: reason)`.
  Future<bool> submitDeclineReason(int tripId, String reason) async {
    final trimmed = reason.trim();
    if (trimmed.isEmpty) return false;
    if (_pendingDeclineTripId == tripId) {
      _pendingDeclineTripId = null;
    }
    if (_pendingReadinessChoiceTripId == tripId) {
      _pendingReadinessChoiceTripId = null;
    }
    await cancelT60Rings(tripId);
    return respondReadiness(tripId, 'declined', reason: trimmed, ringsCount: 1);
  }

  /// Compute scheduled start DateTime in local Cairo time.
  DateTime? getTripScheduledStartTime(Trip trip) {
    if (trip.plannedDate == null) return null;
    final firstDetail =
        (trip.plannedTripDetail != null && trip.plannedTripDetail!.isNotEmpty)
            ? trip.plannedTripDetail!.first
            : null;
    final timeStr = firstDetail?.plannedTimeStamp;
    if (timeStr == null || timeStr.isEmpty) return null;

    try {
      final parts = timeStr.split(':');
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      final second = parts.length > 2 ? int.parse(parts[2].split('.')[0]) : 0;
      final tripDate = DateTime.parse(trip.plannedDate!);
      return DateTime(
        tripDate.year,
        tripDate.month,
        tripDate.day,
        hour,
        minute,
        second,
      );
    } catch (e) {
      return null;
    }
  }

  bool _isTripOngoing(Trip trip) {
    final isCancelledOrDeleted = trip.cancelled == true ||
        trip.isDeleted == true ||
        trip.trashed == true ||
        trip.archived == true ||
        trip.deletedAt != null ||
        trip.status == 'cancelled' ||
        trip.status == 'deleted' ||
        trip.status == 'completed';
    if (isCancelledOrDeleted || trip.endedAt != null) return false;
    return trip.startedAt != null ||
        trip.movementStartedAt != null ||
        trip.status == 'running' ||
        trip.status == 'moving_to_stop' ||
        trip.status == 'at_stop';
  }

  bool _shouldSkipTripAlarms(Trip trip) {
    final tripId = trip.id;
    if (tripId == null) return true;

    // 1. Skip if already started, ended, or cancelled/deleted
    if (trip.movementStartedAt != null ||
        trip.startedAt != null ||
        trip.endedAt != null ||
        trip.cancelled == true ||
        trip.isDeleted == true ||
        trip.trashed == true ||
        trip.archived == true ||
        trip.deletedAt != null ||
        trip.status == 'cancelled' ||
        trip.status == 'deleted' ||
        trip.status == 'completed' ||
        trip.status == 'running' ||
        trip.status == 'moving_to_stop' ||
        trip.status == 'at_stop') {
      return true;
    }

    // 2. Skip if not assigned to this driver
    if (trip.driverId != null &&
        _currentDriverId != null &&
        trip.driverId != _currentDriverId) {
      return true;
    }

    // 3. Skip if another planned trip is currently ongoing (D-5)
    if (_activeOngoingTripId != null && _activeOngoingTripId != tripId) {
      return true;
    }

    return false;
  }

  Future<Map<String, dynamic>?> _loadTripReadinessState(int tripId) async {
    if (_tripReadinessStates.containsKey(tripId)) {
      return _tripReadinessStates[tripId];
    }
    final prefs = await _safeGetPrefs();
    final raw = prefs?.getString('$_prefsKeyPrefix$tripId');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          _tripReadinessStates[tripId] = map;
          return map;
        }
      } catch (_) {}
    }
    return null;
  }

  Future<void> _saveTripReadinessState(
    int tripId, {
    required String status,
    String? scheduledStartIso,
    String? reason,
    int? ringsCount,
    bool? syncPending,
  }) async {
    final existing = await _loadTripReadinessState(tripId);
    final resolvedStartIso =
        scheduledStartIso ?? existing?['scheduled_start']?.toString() ?? '';
    final resolvedRingsCount = ringsCount ??
        (existing?['rings_count'] is int
            ? existing!['rings_count'] as int
            : int.tryParse(existing?['rings_count']?.toString() ?? '1') ?? 1);
    final resolvedSyncPending =
        syncPending ?? (existing?['sync_pending'] == true);

    final state = <String, dynamic>{
      'trip_id': tripId,
      'scheduled_start': resolvedStartIso,
      'status': status,
      'reason': reason ?? existing?['reason'],
      'rings_count': resolvedRingsCount,
      'sync_pending': resolvedSyncPending,
      'updated_at': clock().toIso8601String(),
    };
    _tripReadinessStates[tripId] = state;
    final prefs = await _safeGetPrefs();
    try {
      await prefs?.setString('$_prefsKeyPrefix$tripId', jsonEncode(state));
    } catch (_) {}
  }

  Future<void> _clearTripReadinessState(int tripId) async {
    _tripReadinessStates.remove(tripId);
    final prefs = await _safeGetPrefs();
    try {
      await prefs?.remove('$_prefsKeyPrefix$tripId');
    } catch (_) {}
  }

  Future<String?> getRecordedReadinessStatus(int tripId) async {
    final state = await _loadTripReadinessState(tripId);
    return state?['status']?.toString();
  }

  /// R3: Inspect whether a trip's readiness response is awaiting backend sync retry.
  Future<bool> isReadinessSyncPending(int tripId) async {
    final state = await _loadTripReadinessState(tripId);
    return state?['sync_pending'] == true;
  }

  /// Schedule local alarms for a trip:
  /// - T-60 (3 rings at T-60, T-60+2m, T-60+4m on channel `beepgo_trip_readiness_t60`)
  /// - T-30 (one ring on the start ring channel)
  Future<void> scheduleTripAlarms(Trip trip) async {
    final tripId = trip.id;
    if (tripId == null) return;

    _ensureTimeZones();

    // Cancel existing scheduled notifications for this trip first (idempotent)
    await cancelTripAlarms(tripId, preserveReadinessState: true);

    if (_shouldSkipTripAlarms(trip)) {
      await _loadTrackedTripIds();
      if (_persistedTrackedTripIds.remove(tripId)) {
        await _saveTrackedTripIds();
      }
      return;
    }

    final scheduledStart = getTripScheduledStartTime(trip);
    if (scheduledStart == null) return;

    final scheduledIso = scheduledStart.toIso8601String();
    final existingState = await _loadTripReadinessState(tripId);
    String currentStatus = 'pending';

    if (existingState != null) {
      final previousStartIso =
          existingState['scheduled_start']?.toString() ?? '';
      if (previousStartIso.isNotEmpty && previousStartIso != scheduledIso) {
        // Trip was rescheduled to a new start time -> reset state to pending
        currentStatus = 'pending';
        await _saveTripReadinessState(
          tripId,
          status: 'pending',
          scheduledStartIso: scheduledIso,
          reason: null,
          ringsCount: 1,
          syncPending: false,
        );
      } else {
        currentStatus = existingState['status']?.toString() ?? 'pending';
        if (previousStartIso.isEmpty) {
          await _saveTripReadinessState(
            tripId,
            status: currentStatus,
            scheduledStartIso: scheduledIso,
          );
        }
      }
    } else {
      await _saveTripReadinessState(
        tripId,
        status: 'pending',
        scheduledStartIso: scheduledIso,
        ringsCount: 1,
        syncPending: false,
      );
    }

    final now = clock();
    final notifIds = <int>[];

    // T-60 Alarms: 3 rings, 2 minutes apart (T-60, T-60+2m, T-60+4m)
    if (currentStatus == 'pending') {
      final t60Base = scheduledStart.subtract(const Duration(minutes: 60));
      final ringTimes = <int, DateTime>{
        tripId * 10 + 1: t60Base,
        tripId * 10 + 2: t60Base.add(const Duration(minutes: 2)),
        tripId * 10 + 3: t60Base.add(const Duration(minutes: 4)),
      };

      const t60Details = NotificationDetails(
        android: AndroidNotificationDetails(
          'beepgo_trip_readiness_t60',
          'جاهزية الرحلة (T-60)',
          importance: Importance.max,
          priority: Priority.max,
          actions: [
            AndroidNotificationAction(
              'action_ready',
              'جاهز',
              showsUserInterface: true,
            ),
            AndroidNotificationAction(
              'action_unable',
              'مش هقدر',
              showsUserInterface: true,
            ),
          ],
        ),
      );

      for (final entry in ringTimes.entries) {
        final notifId = entry.key;
        final ringTime = entry.value;
        if (ringTime.isAfter(now)) {
          notifIds.add(notifId);
          try {
            final tzRingTime = tz.TZDateTime(
              tz.local,
              ringTime.year,
              ringTime.month,
              ringTime.day,
              ringTime.hour,
              ringTime.minute,
              ringTime.second,
            );
            await _notificationsPlugin.zonedSchedule(
              notifId,
              'تأكيد الجاهزية — رحلة #${trip.id}',
              'موعد انطلاق رحلتك خلال ساعة واحدة. هل أنت جاهز للتحرك؟',
              tzRingTime,
              t60Details,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              payload: 'readiness_t60:$tripId',
            );
          } catch (e) {
            debugPrint('[TripReadinessAlarmService] Error scheduling T-60: $e');
          }
        }
      }
    }

    // Start ring: rings like a call 30 minutes before the trip (when starting becomes possible)
    if (currentStatus != 'declined') {
      final offerAt = scheduledStart.subtract(const Duration(minutes: startRingMinutesBefore));
      if (offerAt.isAfter(now)) {
        final notifId = tripId * 10 + 5;
        notifIds.add(notifId);

        try {
          final tzOffer = tz.TZDateTime(
            tz.local,
            offerAt.year,
            offerAt.month,
            offerAt.day,
            offerAt.hour,
            offerAt.minute,
            offerAt.second,
          );
          await _notificationsPlugin.zonedSchedule(
            notifId,
            'حان وقت التحرك — رحلة #${trip.id}',
            'رحلتك تبدأ بعد $startRingMinutesBefore دقيقة. اضغط «ابدأ التحرك» للتوجه إلى أول محطة.',
            tzOffer,
            NotificationDetails(
              android: AndroidNotificationDetails(
                startRingChannelId,
                'بدء التحرك',
                importance: Importance.max,
                priority: Priority.max,
                category: AndroidNotificationCategory.call,
                ongoing: true,
                autoCancel: false,
                audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
                // keeps ringing until the captain answers (stops after 10 minutes)
                additionalFlags: Int32List.fromList(<int>[4]),
                timeoutAfter: 10 * 60 * 1000,
                // one action only: trips are assigned, declining is the T-60 «مش هقدر»
                actions: const [
                  AndroidNotificationAction(
                    'action_start_movement',
                    'ابدأ التحرك',
                    showsUserInterface: true,
                    cancelNotification: true,
                  ),
                ],
              ),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: 'movement_start:$tripId',
          );
        } catch (e) {
          debugPrint('[TripReadinessAlarmService] Error scheduling start ring: $e');
        }
      }
    }

    await _loadTrackedTripIds();
    if (notifIds.isNotEmpty) {
      _scheduledNotificationIdsByTrip[tripId] = notifIds;
      _persistedTrackedTripIds.add(tripId);
    } else {
      _persistedTrackedTripIds.remove(tripId);
    }
    await _saveTrackedTripIds();
  }

  /// Cancel only the 3 T-60 readiness rings for a trip (leaving T-30 intact if scheduled).
  Future<void> cancelT60Rings(int tripId) async {
    _noResponseTimersByTrip.remove(tripId)?.cancel();
    final t60Ids = [
      tripId * 10 + 1,
      tripId * 10 + 2,
      tripId * 10 + 3,
    ];
    await _cancelNotificationIds(tripId, t60Ids);
  }

  Future<void> _cancelNotificationIds(int tripId, List<int> idsToCancel) async {
    final tracked = _scheduledNotificationIdsByTrip[tripId];
    if (tracked != null) {
      tracked.removeWhere((id) => idsToCancel.contains(id));
      if (tracked.isEmpty) {
        _scheduledNotificationIdsByTrip.remove(tripId);
      }
    }

    for (final id in idsToCancel) {
      try {
        await _notificationsPlugin.cancel(id);
      } catch (e) {
        debugPrint(
          '[TripReadinessAlarmService] Error cancelling notification $id: $e',
        );
      }
    }
  }

  /// Cancel all scheduled alarms for a given trip.
  Future<void> cancelTripAlarms(
    int tripId, {
    bool preserveReadinessState = false,
  }) async {
    _noResponseTimersByTrip.remove(tripId)?.cancel();
    if (!preserveReadinessState) {
      await _clearTripReadinessState(tripId);
      await _loadTrackedTripIds();
      if (_persistedTrackedTripIds.remove(tripId)) {
        await _saveTrackedTripIds();
      }
    }

    final existingIds = _scheduledNotificationIdsByTrip.remove(tripId) ??
        [
          tripId * 10 + 1,
          tripId * 10 + 2,
          tripId * 10 + 3,
          tripId * 10 + 5,
        ];

    for (final id in existingIds) {
      try {
        await _notificationsPlugin.cancel(id);
      } catch (e) {
        debugPrint(
          '[TripReadinessAlarmService] Error cancelling notification $id: $e',
        );
      }
    }
  }

  /// R2: Cancel all scheduled readiness and movement alarms across all trips (in memory and persisted)
  /// and remove all readiness SharedPreferences keys without calling `plugin.cancelAll()`.
  Future<void> cancelAllAlarms() async {
    final allTrackedTripIds = await _loadTrackedTripIds();
    for (final tripId in allTrackedTripIds) {
      await cancelTripAlarms(tripId);
    }

    _scheduledNotificationIdsByTrip.clear();
    _persistedTrackedTripIds.clear();
    _tripReadinessStates.clear();

    for (final timer in _noResponseTimersByTrip.values) {
      timer.cancel();
    }
    _noResponseTimersByTrip.clear();
    _activeOngoingTripId = null;

    final prefs = await _safeGetPrefs();
    if (prefs != null) {
      try {
        final keysToRemove = prefs
            .getKeys()
            .where(
              (k) => k == _trackedIdsPrefsKey || k.startsWith(_prefsKeyPrefix),
            )
            .toList();
        for (final k in keysToRemove) {
          await prefs.remove(k);
        }
      } catch (_) {}
    }
  }

  /// Sync alarms for all trips (called on trip list load/refresh and weekly schedule fetch).
  Future<void> syncAlarmsForTrips(List<Trip> trips) async {
    // Load persisted tracked trip IDs before scheduling so trips removed after a restart are detected (R2)
    final previouslyTrackedIds = await _loadTrackedTripIds();

    // Detect if any trip in the list is currently ongoing (D-5)
    int? ongoingId;
    for (final trip in trips) {
      if (trip.id != null && _isTripOngoing(trip)) {
        ongoingId = trip.id;
        break;
      }
    }
    _activeOngoingTripId = ongoingId;

    final currentTripIds = <int>{};
    for (final trip in trips) {
      if (trip.id != null) {
        currentTripIds.add(trip.id!);
        await scheduleTripAlarms(trip);
      }
    }

    // R2.3: Cancel alarms for trips (in memory or persisted) no longer in the trip list
    final allTracked = <int>{
      ...previouslyTrackedIds,
      ..._persistedTrackedTripIds,
      ..._scheduledNotificationIdsByTrip.keys,
    };
    for (final trackedId in allTracked) {
      if (!currentTripIds.contains(trackedId)) {
        await cancelTripAlarms(trackedId);
      }
    }

    // R3.2: Retry any pending confirm/decline/no_response readiness states once per sync pass
    await retryPendingReadinessSyncs(trips: trips);

    await checkAndReportOverdueNoResponses(trips: trips);
  }

  /// Handle DP-2 push event: reschedule or cancel alarms.
  Future<void> handleTripPushEvent(
    String eventType,
    int tripId, {
    Trip? updatedTrip,
  }) async {
    switch (eventType) {
      case 'trip_cancelled':
      case 'trip_withdrawn':
      case 'trip_unassigned':
        await cancelTripAlarms(tripId);
        break;
      case 'trip_rescheduled':
        if (updatedTrip != null) {
          await _clearTripReadinessState(tripId);
          await scheduleTripAlarms(updatedTrip);
        } else {
          // R4: Clears readiness state and cancels old T-60/T-30 alarms
          await cancelTripAlarms(tripId);
        }
        break;
      default:
        break;
    }
  }

  /// R3: Retry every persisted readiness state with `sync_pending == true` for trips
  /// that are not started, ended, cancelled, or removed. Sends each once per retry pass.
  Future<void> retryPendingReadinessSyncs({List<Trip>? trips}) async {
    if (_isRetryingPendingSyncs) return;
    if (_apiService == null ||
        _authToken == null ||
        _authToken!.trim().isEmpty) {
      return;
    }

    _isRetryingPendingSyncs = true;
    try {
      final prefs = await _safeGetPrefs();
      if (prefs != null) {
        try {
          for (final key in prefs.getKeys()) {
            if (key.startsWith(_prefsKeyPrefix)) {
              final suffix = key.substring(_prefsKeyPrefix.length);
              final tripId = int.tryParse(suffix);
              if (tripId != null) {
                await _loadTripReadinessState(tripId);
              }
            }
          }
        } catch (_) {}
      }

      final candidateIds = List<int>.from(_tripReadinessStates.keys);
      for (final tripId in candidateIds) {
        final state = await _loadTripReadinessState(tripId);
        if (state == null || state['sync_pending'] != true) {
          continue;
        }

        if (trips != null) {
          Trip? matching;
          for (final t in trips) {
            if (t.id == tripId) {
              matching = t;
              break;
            }
          }
          if (matching == null || _shouldSkipTripAlarms(matching)) {
            // Trip removed or already started/ended/cancelled -> do not retry
            continue;
          }
        }

        final status = state['status']?.toString();
        if (status == null ||
            (status != 'confirmed' &&
                status != 'declined' &&
                status != 'no_response')) {
          continue;
        }
        final reason = state['reason']?.toString();
        final ringsCount = state['rings_count'] is int
            ? state['rings_count'] as int
            : int.tryParse(state['rings_count']?.toString() ?? '1') ?? 1;

        await respondReadiness(
          tripId,
          status,
          reason: reason,
          ringsCount: ringsCount,
          isRetry: true,
        );
      }
    } finally {
      _isRetryingPendingSyncs = false;
    }
  }

  /// Check if any unresponded trip has passed T-60 + 6 minutes (after the 3rd ring at T-60 + 4m)
  /// and send `respondReadiness(tripId, 'no_response', ringsCount: 3)` at most once.
  Future<void> checkAndReportOverdueNoResponses({
    List<Trip>? trips,
    DateTime? now,
  }) async {
    final currentNow = now ?? clock();

    if (trips != null) {
      for (final trip in trips) {
        if (trip.id == null || _shouldSkipTripAlarms(trip)) continue;
        final scheduledStart = getTripScheduledStartTime(trip);
        if (scheduledStart == null) continue;
        final existing = await _loadTripReadinessState(trip.id!);
        if (existing == null) {
          await _saveTripReadinessState(
            trip.id!,
            status: 'pending',
            scheduledStartIso: scheduledStart.toIso8601String(),
            ringsCount: 1,
            syncPending: false,
          );
        }
      }
    }

    final candidateTripIds = <int>{
      ..._tripReadinessStates.keys,
      ..._scheduledNotificationIdsByTrip.keys,
      if (trips != null) ...trips.where((t) => t.id != null).map((t) => t.id!),
    };

    for (final tripId in candidateTripIds) {
      // If trips list was provided, verify the trip is still unstarted and assigned
      if (trips != null) {
        Trip? matching;
        for (final t in trips) {
          if (t.id == tripId) {
            matching = t;
            break;
          }
        }
        if (matching != null && _shouldSkipTripAlarms(matching)) {
          continue;
        }
      }

      final state = await _loadTripReadinessState(tripId);
      if (state == null) continue;

      final status = state['status']?.toString() ?? 'pending';
      if (status != 'pending') {
        // R3.3 / B1.5: Already confirmed, declined (sync_pending or not), or no_response -> never send no_response
        continue;
      }

      final startIso = state['scheduled_start']?.toString() ?? '';
      if (startIso.isEmpty) continue;
      final scheduledStart = DateTime.tryParse(startIso);
      if (scheduledStart == null) continue;

      // 3rd ring is at T-60+4m (scheduledStart - 56m); no_response cutoff is T-60+6m (scheduledStart - 54m)
      final noResponseCutoff =
          scheduledStart.subtract(const Duration(minutes: 54));
      if (!currentNow.isBefore(noResponseCutoff)) {
        await cancelT60Rings(tripId);
        await respondReadiness(tripId, 'no_response', ringsCount: 3);
      }
    }
  }

  /// R3.4: Check whether an ApiException (409/422) means the readiness state was already recorded.
  bool _isAlreadyRecordedException(Object error) {
    if (error is ApiException) {
      if (error.statusCode == 409) {
        return true;
      }
      if (error.statusCode == 422) {
        final msgLower = error.message.toLowerCase();
        final codeLower = (error.code ?? '').toLowerCase();
        final bodyStr = (error.body?.toString() ?? '').toLowerCase();
        if (msgLower.contains('مسبقاً') ||
            msgLower.contains('مسجل') ||
            msgLower.contains('already') ||
            msgLower.contains('recorded') ||
            msgLower.contains('idempotent') ||
            codeLower.contains('already') ||
            codeLower.contains('idempotent') ||
            bodyStr.contains('idempotent')) {
          return true;
        }
      }
    }
    return false;
  }

  /// Record readiness response to backend API (`confirmed` | `declined` | `no_response`).
  Future<bool> respondReadiness(
    int plannedTripId,
    String status, {
    String? reason,
    int ringsCount = 1,
    bool isRetry = false,
  }) async {
    final existingState = await _loadTripReadinessState(plannedTripId);
    final existingStatus = existingState?['status']?.toString();
    final existingSyncPending = existingState?['sync_pending'] == true;

    if (status == 'no_response') {
      // B1.5 & R3.3: no_response is never sent after confirmed / declined (pending sync or not),
      // and never sent again once no_response is already recorded & synced.
      if (existingStatus == 'confirmed' || existingStatus == 'declined') {
        return false;
      }
      if (!isRetry && existingStatus == 'no_response' && !existingSyncPending) {
        return false;
      }
    }

    if (status == 'confirmed' || status == 'declined') {
      await cancelT60Rings(plannedTripId);
      if (status == 'declined') {
        await _cancelNotificationIds(plannedTripId, [plannedTripId * 10 + 5]);
      }
      if (!isRetry && existingStatus == status && !existingSyncPending) {
        return true;
      }
      await _saveTripReadinessState(
        plannedTripId,
        status: status,
        reason: reason,
        ringsCount: ringsCount,
        syncPending: true,
      );
    } else if (status == 'no_response') {
      await _saveTripReadinessState(
        plannedTripId,
        status: status,
        reason: reason,
        ringsCount: ringsCount,
        syncPending: true,
      );
    }

    if (_apiService == null ||
        _authToken == null ||
        _authToken!.trim().isEmpty) {
      return false;
    }

    try {
      final res = await _apiService!.sendTripReadiness(
        _authToken!,
        plannedTripId,
        status,
        reason: reason,
        ringsCount: ringsCount,
      );
      final ok = res['success'] == true || res['idempotent'] == true;
      if (ok) {
        await _saveTripReadinessState(
          plannedTripId,
          status: status,
          reason: reason,
          ringsCount: ringsCount,
          syncPending: false,
        );
      }
      return ok;
    } catch (e) {
      if (_isAlreadyRecordedException(e)) {
        await _saveTripReadinessState(
          plannedTripId,
          status: status,
          reason: reason,
          ringsCount: ringsCount,
          syncPending: false,
        );
        return true;
      }
      debugPrint('[TripReadinessAlarmService] Failed to send readiness: $e');
      return false;
    }
  }

  /// Reset internal singleton state between unit tests.
  /// When [keepPrefs] is true (R2 tests), simulates an app restart where in-memory maps are cleared
  /// while SharedPreferences persists on disk.
  @visibleForTesting
  Future<void> resetForTesting({bool keepPrefs = false}) async {
    for (final timer in _noResponseTimersByTrip.values) {
      timer.cancel();
    }
    _noResponseTimersByTrip.clear();
    _scheduledNotificationIdsByTrip.clear();
    _persistedTrackedTripIds.clear();
    _trackedIdsLoadedFromPrefs = false;
    _tripReadinessStates.clear();
    _isRetryingPendingSyncs = false;
    _initialized = false;
    _apiService = null;
    _authToken = null;
    _currentDriverId = null;
    _activeOngoingTripId = null;
    _pendingLaunchResponse = null;
    _pendingDeclineTripId = null;
    _pendingReadinessChoiceTripId = null;
    _pendingMovementTripId = null;
    _pendingStartPromptTripId = null;
    onDeclineReasonRequested = null;
    onReadinessChoiceRequested = null;
    onOpenTripForMovementRequested = null;
    onStartPromptRequested = null;
    onDocumentUpdateFromNotificationRequested = null;
    onAppNotificationResponse = null;
    clock = DateTime.now;

    if (!keepPrefs) {
      final prefs = await _safeGetPrefs();
      if (prefs != null) {
        try {
          final keysToRemove = prefs
              .getKeys()
              .where(
                (k) =>
                    k == _trackedIdsPrefsKey || k.startsWith(_prefsKeyPrefix),
              )
              .toList();
          for (final k in keysToRemove) {
            await prefs.remove(k);
          }
        } catch (_) {}
      }
    }
  }
}
