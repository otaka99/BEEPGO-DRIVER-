import 'package:beepgo_driver/utils/log.dart';


import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:beepgo_driver/model/driver_data.dart';
import 'package:beepgo_driver/model/driver_document.dart';
import 'package:beepgo_driver/model/trip_history_item.dart';
import 'package:beepgo_driver/model/driver_performance.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:geolocator/geolocator.dart';
import 'package:beepgo_driver/utils/navigation_perf_metrics.dart';
import 'package:beepgo_driver/utils/stop_progression_helper.dart';
import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/connection/response/auth_response.dart';
import 'package:beepgo_driver/connection/utils.dart';
import 'package:beepgo_driver/model/loading_state.dart';
import 'package:beepgo_driver/model/my_notification.dart';
import 'package:beepgo_driver/model/push_notification.dart';
import 'package:beepgo_driver/model/setting.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/model/user.dart';
import 'package:beepgo_driver/model/emergency_reason.dart';
import 'package:beepgo_driver/model/passenger_manifest.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/services/token_storage.dart';
import 'package:beepgo_driver/services/trip_readiness_alarm_service.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:beepgo_driver/utils/tools.dart';
import 'package:beepgo_driver/utils/auth.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:shared_preferences/shared_preferences.dart';

import '../connection/response/update_bus_location_response.dart';
import '../model/payment_info.dart';
import '../model/driver_wallet_summary.dart';
import '../model/driver_wallet_transaction_item.dart';
import '../model/faq_item.dart';
import '../model/stop.dart';
import '../model/driver_service_item.dart';
import '../model/driver_complaint_suggestion_item.dart';
import '../model/driver_support_ticket_item.dart';

class ThisApplicationViewModel extends ChangeNotifier {
  final AllApis _apiService;
  String? firebaseToken;
  bool isActionLoading = false;

  // Phase 9: GPS Permission & Availability State
  bool isLocationServiceEnabled = true;
  LocationPermission locationPermissionStatus = LocationPermission.whileInUse;
  bool isGpsBlocked = false;

  bool _isTrackingExpectedForActiveTrip = false;
  int? _activeTrackingTripId;
  Timer? _stationaryHeartbeatTimer;
  DateTime? _lastGpsUploadTime;
  DateTime? lastLocationReceivedAt;
  DateTime? lastLocationUploadSuccessAt;
  DateTime? lastSuccessfulTripSyncAt;
  bool _isNetworkConnected = true;
  bool get isNetworkConnected => _isNetworkConnected;
  String _appVersionLabel = '';
  String get appVersionLabel => _appVersionLabel;

  DateTime? get latestSuccessfulSyncAt {
    final tripSync = lastSuccessfulTripSyncAt;
    final gpsSync = lastLocationUploadSuccessAt;
    if (tripSync == null) return gpsSync;
    if (gpsSync == null) return tripSync;
    return tripSync.isAfter(gpsSync) ? tripSync : gpsSync;
  }

  static String formatAppVersionInfo(PackageInfo info) {
    final version = info.version.trim();
    final build = info.buildNumber.trim();
    if (version.isEmpty && build.isEmpty) return '';
    if (build.isEmpty) return version;
    return '$version ($build)';
  }

  Future<void> loadAppVersionInfo({
    Future<PackageInfo> Function()? packageInfoLoader,
  }) async {
    try {
      final loader = packageInfoLoader ?? PackageInfo.fromPlatform;
      final info = await loader();
      final formatted = formatAppVersionInfo(info);
      if (formatted.isNotEmpty && formatted != _appVersionLabel) {
        _appVersionLabel = formatted;
        notifyListeners();
      }
    } catch (_) {
      // Safe no-op in headless/test environments without platform channel
    }
  }

  Position? _latestTrackedPosition;
  Position? get latestTrackedPosition => _latestTrackedPosition;

  final StreamController<Position> _trackedPositionController =
      StreamController<Position>.broadcast();
  Stream<Position> get trackedPositionStream => _trackedPositionController.stream;

  bool _isStartingTracking = false;
  int _trackingSessionNonce = 0;
  int _streamRecoveryAttempts = 0;
  Timer? _streamRecoveryTimer;

  _PendingLocationUpdate? _pendingLocationUpdate;
  bool _isLocationUploadInFlight = false;
  int _uploadRetryAttempts = 0;
  Timer? _pendingUploadRetryTimer;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  static const Duration _streamStaleThreshold = Duration(seconds: 75);
  static const List<int> _streamRecoveryBackoffSeconds = [3, 6, 12, 20, 30];
  static const List<int> _uploadRetryBackoffSeconds = [5, 10, 20, 30];
  static const int _maxStreamRecoveryAttempts = 10;
  static const int _maxUploadRetryAttempts = 12;

  StreamSubscription<ServiceStatus>? _serviceStatusSubscription;

  ThisApplicationViewModel({
    AllApis? apiService,
    bool skipPlatformInit = false,
  }) : _apiService = apiService ?? serviceLocator<AllApis>() {
    if (!skipPlatformInit) {
      initLocationServiceMonitoring();
      loadAppVersionInfo();
    }
  }

  void recordObservedPosition(Position pos) {
    _latestTrackedPosition = pos;
    lastLocationReceivedAt = DateTime.now();
    if (!_trackedPositionController.isClosed) {
      _trackedPositionController.add(pos);
    }
  }

  bool _isTrackingStreamMissingOrStale() {
    if (_backgroundTrackingStream == null) return true;
    final lastRecv = lastLocationReceivedAt;
    if (lastRecv == null) return true;
    return DateTime.now().difference(lastRecv) >= _streamStaleThreshold;
  }

  void initLocationServiceMonitoring() {
    _serviceStatusSubscription?.cancel();
    _serviceStatusSubscription = Geolocator.getServiceStatusStream().listen((ServiceStatus status) {
      isLocationServiceEnabled = (status == ServiceStatus.enabled);
      evaluateGpsBlockedAndRecovery();
    });

    _connectivitySubscription?.cancel();
    Connectivity().checkConnectivity().then((List<ConnectivityResult> results) {
      final hasNetwork = results.any((r) => r != ConnectivityResult.none);
      if (hasNetwork != _isNetworkConnected) {
        _isNetworkConnected = hasNetwork;
        notifyListeners();
      }
    }).catchError((_) {});

    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      final hasNetwork = results.any((r) => r != ConnectivityResult.none);
      final changed = (hasNetwork != _isNetworkConnected);
      _isNetworkConnected = hasNetwork;
      if (hasNetwork && _pendingLocationUpdate != null) {
        _uploadRetryAttempts = 0;
        _pendingUploadRetryTimer?.cancel();
        _flushPendingLocationUpdate();
      }
      if (changed) {
        notifyListeners();
      }
    });
  }

  Trip? get activeRunningTrip {
    try {
      return myTrips.firstWhere((t) => t.startedAt != null && t.endedAt == null);
    } catch (_) {
      return null;
    }
  }

  int _skipDecisionPushRevision = 0;
  int get skipDecisionPushRevision => _skipDecisionPushRevision;

  // DP-2 §6.1 & §6.2: Trip change push & backend termination tracking
  int _tripChangePushRevision = 0;
  int get tripChangePushRevision => _tripChangePushRevision;
  int? _lastTripChangePushTripId;
  int? get lastTripChangePushTripId => _lastTripChangePushTripId;
  String? _lastTripChangePushType;
  String? get lastTripChangePushType => _lastTripChangePushType;
  final Map<int, Map<String, String?>> _terminatedTrips = {};

  bool get isBackgroundTrackingExpected => _isTrackingExpectedForActiveTrip;
  int? get activeTrackingTripId => _activeTrackingTripId;
  bool get hasPendingLocationUpload => _pendingLocationUpdate != null;

  Map<String, String?>? getTerminatedInfoForTrip(int? tripId) {
    if (tripId == null) return null;
    return _terminatedTrips[tripId];
  }

  void clearTerminatedInfoForTrip(int? tripId) {
    if (tripId == null) return;
    _terminatedTrips.remove(tripId);
  }

  void _recordTripTermination(int tripId, {String? cause, String? reasonText}) {
    _terminatedTrips[tripId] = {
      'cause': cause,
      'reason_text': reasonText,
    };
  }

  Future<void> onTripChangePushReceived(
    int? plannedTripId,
    String type, {
    String? reasonText,
    String? cause,
  }) async {
    _tripChangePushRevision++;
    _lastTripChangePushTripId = plannedTripId;
    _lastTripChangePushType = type;

    if (plannedTripId != null &&
        (type == 'trip_cancelled' ||
            type == 'trip_withdrawn' ||
            type == 'trip_unassigned')) {
      await TripReadinessAlarmService().handleTripPushEvent(type, plannedTripId);
    }

    // Accelerator only: always refresh the driver's trips list (and re-sync alarms)
    final tripsRefreshFuture = getDriverTripsEndpoint();

    final openTripId = activeRunningTrip?.id ?? plannedTrip?.id;
    final bool targetsOpenTrip = plannedTripId != null &&
        (plannedTripId == openTripId || plannedTripId == _activeTrackingTripId);

    if (targetsOpenTrip) {
      if (type == 'trip_cancelled' ||
          type == 'trip_unassigned' ||
          type == 'trip_withdrawn') {
        _recordTripTermination(
          plannedTripId,
          cause: cause ?? type,
          reasonText: reasonText,
        );
      }
      await fetchPlannedTripDetailsQuietly(plannedTripId, forceFresh: true);
    }

    await tripsRefreshFuture;
    notifyListeners();
  }

  int? _lastRequestedDocumentUpdateId;
  int? get lastRequestedDocumentUpdateId => _lastRequestedDocumentUpdateId;

  /// FP-1C G3 & G3-R (B7, R5): Handle `document_update_requested` push (foreground, opened, initial, or local notification tap).
  /// Refreshes driver data from server, then (when [navigate] is true) requests navigation to the existing document screen focused on `document_id`.
  Future<void> onDocumentUpdateRequestedPushReceived(
    Map<String, dynamic> data, {
    void Function(int? documentId, String? documentName, String? reason)?
        onNavigateToDocument,
    bool navigate = true,
  }) async {
    final rawDocId = data['document_id'] ?? data['related_id'];
    final parsedDocId =
        rawDocId != null ? int.tryParse(rawDocId.toString()) : null;
    final docName = data['document_name']?.toString();
    final reason = data['reason']?.toString();

    _lastRequestedDocumentUpdateId = parsedDocId;

    await getDriverDataFromServer();

    if (navigate) {
      if (onNavigateToDocument != null) {
        onNavigateToDocument(parsedDocId, docName, reason);
      } else if (TripReadinessAlarmService()
              .onDocumentUpdateFromNotificationRequested !=
          null) {
        TripReadinessAlarmService().onDocumentUpdateFromNotificationRequested!(
          parsedDocId,
          docName,
          reason,
        );
      }
    }

    notifyListeners();
  }

  Future<void> onSkipDecisionPushReceived(int? plannedTripId) async {
    final targetId = plannedTripId ?? activeRunningTrip?.id ?? plannedTrip?.id;
    _skipDecisionPushRevision++;
    if (targetId != null) {
      await fetchPlannedTripDetailsQuietly(targetId, forceFresh: true);
    }
    notifyListeners();
  }

  Future<void> onAppResumed() async {
    if (apiToken != null) {
      TripReadinessAlarmService().setApiService(
        _apiService,
        apiToken!,
        driverId: currentUser?.id,
      );
    }
    await TripReadinessAlarmService().retryPendingReadinessSyncs(
      trips: myTrips.isNotEmpty ? myTrips : null,
    );
    await TripReadinessAlarmService()
        .checkAndReportOverdueNoResponses(trips: myTrips);
    await checkLocationAndPermissionStatus(requestIfDenied: false);
    final activeTrip = activeRunningTrip;
    if (activeTrip?.id != null) {
      // DP-1: Always force one server lifecycle sync on resume/reconnect so state
      // and any unacknowledged skip decisions recover without depending on push.
      await fetchPlannedTripDetailsQuietly(activeTrip!.id!, forceFresh: true);
    }
    if (activeTrip?.id != null && !isGpsBlocked) {
      _streamRecoveryAttempts = 0;
      if (!_isTrackingExpectedForActiveTrip || _activeTrackingTripId != activeTrip!.id) {
        startBackgroundTracking(activeTrip!.id!, isRecovery: true);
      } else if (_isTrackingStreamMissingOrStale()) {
        startBackgroundTracking(activeTrip.id!, isRecovery: true);
      }
      if (_pendingLocationUpdate != null) {
        _uploadRetryAttempts = 0;
        _pendingUploadRetryTimer?.cancel();
        _flushPendingLocationUpdate();
      }
    }
  }

  Future<void> checkLocationAndPermissionStatus({bool requestIfDenied = false}) async {
    try {
      isLocationServiceEnabled = await Geolocator.isLocationServiceEnabled();
      locationPermissionStatus = await Geolocator.checkPermission();

      if (requestIfDenied && locationPermissionStatus == LocationPermission.denied) {
        locationPermissionStatus = await Geolocator.requestPermission();
      }
    } catch (_) {
      // Safe fallback in headless test environments without Geolocator platform channel
    }

    evaluateGpsBlockedAndRecovery();
  }

  void evaluateGpsBlockedAndRecovery() {
    final activeTrip = activeRunningTrip;
    final bool permissionValid = locationPermissionStatus == LocationPermission.whileInUse ||
        locationPermissionStatus == LocationPermission.always;
    
    final bool gpsAvailable = isLocationServiceEnabled && permissionValid;

    if (activeTrip != null) {
      if (!gpsAvailable) {
        isGpsBlocked = true;
        if (_backgroundTrackingStream != null) {
          stopBackgroundTracking(preserveTrackingState: true);
        }
      } else {
        final bool wasBlocked = isGpsBlocked;
        isGpsBlocked = false;

        // Resume tracking if tracking was expected for this active trip and stream is missing or stale
        if ((wasBlocked || _isTrackingStreamMissingOrStale()) &&
            _isTrackingExpectedForActiveTrip &&
            _activeTrackingTripId == activeTrip.id) {
          _streamRecoveryAttempts = 0;
          startBackgroundTracking(activeTrip.id!, isRecovery: true);
        }
      }
    } else {
      isGpsBlocked = false;
    }

    notifyListeners();
  }

  /////////////////////////////UserPublicProfile///////////////////////////////

  //uploadAvatar
  LoadingState uploadAvatarLoadingState = LoadingState();
  String? tempAvatarLocalPath;

  Future<void> uploadAvatarEndpoint(String? imagePath) async {
    if (apiToken == null || imagePath == null) return;

    tempAvatarLocalPath = imagePath;
    uploadAvatarLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    notifyListeners();

    try {
      final resp = await _apiService.uploadAvatar(apiToken!, imagePath);
      if (resp != null) {
        currentUser!.avatar = resp;
        uploadAvatarLoadingState.loadError = null;
        uploadAvatarLoadingState.error = null;
        // Reload driver data
        await getDriverDataFromServer();
      } else {
        throw Exception("failed");
      }
    } catch (e) {
      if (kDebugMode) {
        logDebug("Error uploading avatar: $e");
      }
      uploadAvatarLoadingState.loadError = 1;
      uploadAvatarLoadingState.error = e.toString();
      Fluttertoast.showToast(
        msg: "تعذر رفع الصورة، حاول مرة أخرى.",
        toastLength: Toast.LENGTH_LONG,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.redAccent,
        textColor: Colors.white,
      );
    } finally {
      tempAvatarLocalPath = null;
      uploadAvatarLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
      notifyListeners();
    }
  }

  ////////////////////////////////////Airports/////////////////////////////////

  /////////////////////////////////////////////Auth///////////////////////////

  Auth auth = serviceLocator<Auth>();
  bool? isLoggedIn;
  String? apiToken;
  DbUser? currentUser;

  LoadingState? signInLoadingState = LoadingState();
  LoadingState? signOutLoadingState = LoadingState();
  LoadingState? signUpLoadingState = LoadingState();

  Future<void> initPlatformState() async {
    final DeviceInfoPlugin deviceInfoPlugin = DeviceInfoPlugin();

    try {
      if (Platform.isAndroid) {
        deviceData = _readAndroidBuildData(await deviceInfoPlugin.androidInfo);
      } else if (Platform.isIOS) {
        deviceData = _readIosDeviceInfo(await deviceInfoPlugin.iosInfo);
      }
    } on PlatformException {
      deviceData = <String, dynamic>{
        'Error:': 'Failed to get platform version.'
      };
    }
  }

  Map<String, dynamic> _readAndroidBuildData(AndroidDeviceInfo build) {
    return <String, dynamic>{
      'version.securityPatch': build.version.securityPatch,
      'version.sdkInt': build.version.sdkInt,
      'version.release': build.version.release,
      'version.previewSdkInt': build.version.previewSdkInt,
      'version.incremental': build.version.incremental,
      'version.codename': build.version.codename,
      'version.baseOS': build.version.baseOS,
      'board': build.board,
      'bootloader': build.bootloader,
      'brand': build.brand,
      'device': build.device,
      'display': build.display,
      'fingerprint': build.fingerprint,
      'hardware': build.hardware,
      'host': build.host,
      'id': build.id,
      'manufacturer': build.manufacturer,
      'model': build.model,
      'product': build.product,
      'supported32BitAbis': build.supported32BitAbis,
      'supported64BitAbis': build.supported64BitAbis,
      'supportedAbis': build.supportedAbis,
      'tags': build.tags,
      'type': build.type,
      'isPhysicalDevice': build.isPhysicalDevice,
      'androidId': build.id,
      'systemFeatures': build.systemFeatures,
    };
  }

  Map<String, dynamic> _readIosDeviceInfo(IosDeviceInfo data) {
    return <String, dynamic>{
      'name': data.name,
      'systemName': data.systemName,
      'systemVersion': data.systemVersion,
      'model': data.model,
      'localizedModel': data.localizedModel,
      'identifierForVendor': data.identifierForVendor,
      'isPhysicalDevice': data.isPhysicalDevice,
      'utsname.sysname:': data.utsname.sysname,
      'utsname.nodename:': data.utsname.nodename,
      'utsname.release:': data.utsname.release,
      'utsname.version:': data.utsname.version,
      'utsname.machine:': data.utsname.machine,
    };
  }

  Future<void> isUserLoggedIn() async {
    await loadCachedWorkingStatus();
    await getCurrentUser();
    String? t = await getApiToken();
    bool isUserLoggedIn = (t != null);
    if(isUserLoggedIn == true) {
      try {
        AuthResponse? resp = await _apiService.verifyUser(
            apiToken!, deviceData["model"]);
        if (resp == null) {
          await getCurrentUser();
          await loadCachedWorkingStatus();
        }
        else {
          currentUser = resp.user;
          settings ??= Setting();
          settings = resp.settings;
          if (resp.driverData != null) {
            driverData = resp.driverData!;
            setDriverWorkingStatus(driverData.workingStatus ?? 'active');
          } else {
            setDriverWorkingStatus('active');
          }
          if (currentUser?.role != 2) {
            signOut();
          }
        }
      }
      catch (e) {
        if (kDebugMode) {
          logDebug("verifyUser non-fatal error: $e");
        }
        bool isUnauthenticated = false;
        if (e is ApiException && e.statusCode == 401) {
          isUnauthenticated = true;
        } else {
          final errStr = e.toString().toLowerCase();
          if (errStr.contains('401') || errStr.contains('unauthenticated') || errStr.contains('unauthorized')) {
            isUnauthenticated = true;
          }
        }

        if (isUnauthenticated) {
          signOut();
        } else {
          // Transient network or server error: maintain session from cached SharedPreferences
          await getCurrentUser();
          await loadCachedWorkingStatus();
        }
      }
    }
    //check if otp is required
    bool? otpRequired = settings?.otpRequired ?? false;
    if(otpRequired == false) {
      isLoggedIn = isUserLoggedIn;
    }
    if (isLoggedIn == true && apiToken != null) {
      TripReadinessAlarmService().setApiService(
        _apiService,
        apiToken!,
        driverId: currentUser?.id,
      );
      syncReadinessInBackground();
    }
    notifyListeners();
  }

  /// Run pending readiness syncs and overdue no-response checks asynchronously
  /// without blocking login or session restoration.
  void syncReadinessInBackground() {
    if (apiToken == null) return;
    final alarmService = TripReadinessAlarmService();
    alarmService.setApiService(
      _apiService,
      apiToken!,
      driverId: currentUser?.id,
    );
    unawaited(
      alarmService
          .retryPendingReadinessSyncs(
            trips: myTrips.isNotEmpty ? myTrips : null,
          )
          .then((_) => alarmService.checkAndReportOverdueNoResponses(
                trips: myTrips,
              ))
          .catchError((e) {
            if (kDebugMode) {
              logDebug("[Readiness Sync Background Error] $e");
            }
          }),
    );
  }

  Future<bool?> getOtpRequired() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool('otpRequired');
  }

  //set OTP required
  Future<void> setOtpRequired(bool otpRequired) async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool('otpRequired', otpRequired);
  }

  TokenStorage get _tokenStorage => serviceLocator.isRegistered<TokenStorage>()
      ? serviceLocator<TokenStorage>()
      : TokenStorage();

  Future<String?> getApiToken() async {
    bool otpRequired = await getOtpRequired() ?? false;
    if(otpRequired) {
      return null;
    }
    if (apiToken == null) {
      apiToken = await _tokenStorage.readToken();
    }
    return apiToken;
  }

  Future<DbUser?> getCurrentUser() async {
    if (currentUser == null) {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      String? currentUserString = prefs.getString('currentUser');

      if (currentUserString == null) return null;

      dynamic currentUserDynamic = jsonDecode(currentUserString);
      currentUser = DbUser.fromJson(currentUserDynamic);
    }
    return currentUser;
  }


  //getCurrentUserFromServer
  LoadingState getCurrentUserLoadingState = LoadingState();
  int _driverDataRefreshCount = 0;
  int get driverDataRefreshCount => _driverDataRefreshCount;

  Future<void> getDriverDataFromServer() async {
    if (apiToken == null) {
      try {
        apiToken = await _tokenStorage.readToken();
      } catch (_) {}
    }
    if (apiToken != null) {
      _driverDataRefreshCount++;
      TripReadinessAlarmService().setApiService(
        _apiService,
        apiToken!,
        driverId: currentUser?.id,
      );
      final completer = Completer<void>();
      final future = _apiService.getDriverData(apiToken!);
      future.then((_) {}, onError: (_) {
        if (!completer.isCompleted) {
          completer.complete();
        }
      });
      callEndpoint(future,
          getCurrentUserLoadingState, notifyListeners, (resp) async {
            try {
              currentUser = resp.user;
              if (kDebugMode) {
                logDebug("[Assigned Bus Debug] getDriverDataFromServer returned bus: ${currentUser?.bus}");
              }
              if (resp.driverData != null) {
                driverData = resp.driverData!;
                setDriverWorkingStatus(driverData.workingStatus ?? 'active');
              } else {
                setDriverWorkingStatus('active');
              }
              if (apiToken != null) {
                TripReadinessAlarmService().setApiService(
                  _apiService,
                  apiToken!,
                  driverId: currentUser?.id,
                );
              }
              try {
                SharedPreferences prefs = await SharedPreferences.getInstance();
                if (currentUser != null) {
                  await prefs.setString('currentUser', jsonEncode(currentUser));
                } else {
                  await prefs.remove('currentUser');
                }
              } catch (_) {}
              getCurrentUserLoadingState.setError(null);
              fetchDriverPerformance();
            } finally {
              if (!completer.isCompleted) {
                completer.complete();
              }
            }
          });
      await completer.future;
    }
  }


  Future<String?> signOut() async {
    signOutLoadingState?.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    try {
      await TripReadinessAlarmService().cancelAllAlarms();
      await TripReadinessAlarmService().clearPersistedReadinessStates();
      TripReadinessAlarmService().clearAuth();
      await auth.signOut().catchError((e) async {
        await onError(e, signOutLoadingState!);
      });
      clearAllUserData();

      apiToken = null;
      currentUser = null;
      try {
        await _tokenStorage.deleteToken();
        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.remove('currentUser');
        await prefs.remove('otpRequired');
        await isUserLoggedIn();
      } catch (_) {}
      isLoggedIn = false;
      return null;
    } finally {
      signOutLoadingState?.setLoadingStatus(ScreenState.FINISH, notifyListeners);
    }
  }

  Future<String> _resolveFcmToken() async {
    if (firebaseToken != null && firebaseToken!.isNotEmpty) {
      return firebaseToken!;
    }
    try {
      firebaseToken = await FirebaseMessaging.instance
          .getToken()
          .timeout(const Duration(seconds: 3));
    } catch (_) {}
    return firebaseToken ?? '';
  }

  // the last sign-in had a login but no BeepGo account behind it
  bool _accountNotFound = false;

  static bool _isAccountNotFound(Object? e) {
    if (e is! ApiException || e.statusCode != 422) return false;
    final body = e.body;
    return body is Map && body['errors'] is Map && body['errors']['role'] != null;
  }

  Future<void> authWithOurServer(String? name, String token, bool signIn) async {
    AuthResponse? authResponse;
    final fcmToken = await _resolveFcmToken();
    if (signIn) {
      signInLoadingState?.setError(null);
      _accountNotFound = false;
      authResponse = await _apiService
          .loginViaToken(token, deviceData["model"], fcmToken)
          .catchError((e) async {
        _accountNotFound = _isAccountNotFound(e);
        if (_accountNotFound) {
          signInLoadingState?.setError(1);
          signInLoadingState?.error = 'الحساب غير موجود. يرجى إنشاء حساب أولاً.';
          signInLoadingState?.setLoadingStatus(ScreenState.FINISH, notifyListeners);
          return null;
        }
        if (e is ApiException && e.code == 'account_pending_deletion') {
          try {
            await auth.signOut();
          } catch (_) {}
          signInLoadingState?.setError(1);
          signInLoadingState?.error = 'account_pending_deletion';
          signInLoadingState?.setLoadingStatus(ScreenState.FINISH, notifyListeners);
          return null;
        }
        await onError(e, signInLoadingState!);
        return null;
      });
      if (authResponse != null) {
        currentUser = authResponse.user;
        if(authResponse.driverData != null) {
          driverData = authResponse.driverData!;
          setDriverWorkingStatus(driverData.workingStatus ?? 'active');
        } else {
          setDriverWorkingStatus('active');
        }
        if (currentUser?.role != 2) {
          await signOut();
          signInLoadingState?.setError(1);
          signInLoadingState?.error = 'هذا البريد الإلكتروني مسجل بحساب آخر في BeepGo وليس حساب كابتن.';
          signInLoadingState?.setLoadingStatus(ScreenState.FINISH, notifyListeners);
          return;
        }
        apiToken = authResponse.token;
        settings = authResponse.settings;
        if (apiToken != null) {
          TripReadinessAlarmService().setApiService(
            _apiService,
            apiToken!,
            driverId: currentUser?.id,
          );
        }
        getNotificationsEndpoint();
      }
    } else {
      //sign up
      signUpLoadingState?.setError(null);
      authResponse = await _apiService
          .createUser(name!, token, deviceData["model"], fcmToken)
          .catchError((e) async {
        await onError(e, signUpLoadingState!);
        return null;
      });
      if (authResponse != null) {
        currentUser = authResponse.user;
        apiToken = authResponse.token;
        settings = authResponse.settings;
        if (apiToken != null) {
          TripReadinessAlarmService().setApiService(
            _apiService,
            apiToken!,
            driverId: currentUser?.id,
          );
        }
      }
    }

    if (apiToken != null && currentUser != null) {
      await _tokenStorage.writeToken(apiToken!);
      //check if otp is required
      if (authResponse != null && authResponse.settings != null) {
        settings ??= Setting();
        settings = authResponse.settings;
        if (settings?.otpRequired == true) {
          await setOtpRequired(true);
        }
        else {
          await setOtpRequired(false);
        }
      }
      String currentUserString = jsonEncode(currentUser?.toJson());
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString('currentUser', currentUserString);
      signInLoadingState?.setError(null);
    }

    if (authResponse != null) {
      currentUser = authResponse.user;
      apiToken = authResponse.token;
      getPaymentsEndpoint();
      // settings = authResponse.settings;
    }
    //getShopperProfileEndpoint();
  }


  LoadingState resetPasswordLoadingState = LoadingState();

  void resetPassword(String email, BuildContext context) {
    resetPasswordLoadingState.setError(null);
    resetPasswordLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    auth.sendPasswordResetEmail(email).then((value) {
      resetPasswordLoadingState.setError(null);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            elevation: 0,
            duration: const Duration(seconds: 4),
            content: Directionality(
              textDirection: TextDirection.rtl,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFF16A34A),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    )
                  ],
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline, color: Colors.white, size: 24),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        "تم إرسال رابط استعادة كلمة المرور إلى بريدك الإلكتروني.",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () {
                        ScaffoldMessenger.of(context).hideCurrentSnackBar();
                      },
                      child: const Icon(Icons.close, color: Colors.white, size: 20),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        Navigator.pop(context);
      }
    }).catchError((e) async {
      await onError(e, resetPasswordLoadingState);
    }).whenComplete(() {
      resetPasswordLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
      notifyListeners();
    });
  }

  Future<String?> signIn(String? email, String? password) async {
    signInLoadingState?.setError(null);
    apiToken = null;
    signInLoadingState?.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    String? token = await auth.signIn(email!, password!).catchError((e) async {
      signInLoadingState?.setLoadingStatus(ScreenState.FINISH, notifyListeners);
      await onError(e, signInLoadingState!);
      return null;
    });
    if (token != null) {
      await authWithOurServer(null, token, true);
    }
    if (apiToken != null && currentUser != null) {
      final bool otpRequired = settings?.otpRequired ?? false;
      isLoggedIn = !otpRequired;
      notifyListeners();
    } else {
      isLoggedIn = false;
      notifyListeners();
    }
    return apiToken;
  }

  Future<String?> signUp(String? name, String? email, String? password) async {
    signUpLoadingState?.setError(null);
    apiToken = null;
    signUpLoadingState?.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    String? token;
    bool emailRegistered = false;
    try {
      token = await auth.createUser(email, password);
    } catch (e) {
      if (e is FirebaseAuthException && e.code == 'email-already-in-use') {
        emailRegistered = true;
      } else {
        await onError(e, signUpLoadingState!);
      }
    }
    if (emailRegistered) {
      await _continueWithExistingLogin(name, email!, password!);
    } else if (token != null) {
      await authWithOurServer(name, token, false);
    }
    await isUserLoggedIn();
    signUpLoadingState?.setLoadingStatus(ScreenState.FINISH, notifyListeners);
    return apiToken;
  }

  /// The email already has a login: an earlier sign up stopped half way, or the person
  /// already has an account. With the right password the first one is completed and the
  /// second one is signed in; an existing account is never registered again.
  Future<void> _continueWithExistingLogin(
      String? name, String email, String password) async {
    String? token;
    try {
      token = await auth.signIn(email, password);
    } catch (e) {
      const wrongPassword = ['wrong-password', 'invalid-credential', 'user-not-found'];
      await onError(
          e is FirebaseAuthException && wrongPassword.contains(e.code)
              ? FirebaseAuthException(code: 'email-already-in-use')
              : e,
          signUpLoadingState!);
      return;
    }
    if (token == null) return;
    await authWithOurServer(null, token, true);
    if (_accountNotFound) {
      signInLoadingState?.setError(null);
      await authWithOurServer(name, token, false);
    } else if (apiToken == null) {
      signUpLoadingState?.error = signInLoadingState?.error;
      signUpLoadingState?.setError(1);
      signInLoadingState?.setError(null);
    }
  }

  ////////////////////////////////delete account///////////////////////////////
  //requestDeleteAccount
  LoadingState requestDeleteAccountLoadingState = LoadingState();
  Future<bool> requestDeleteAccountEndpoint() async {
    if (apiToken == null) return false;
    requestDeleteAccountLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    requestDeleteAccountLoadingState.setError(null);
    requestDeleteAccountLoadingState.error = null;
    try {
      await _apiService.requestDeleteAccount(apiToken!);
      await signOut();
      return true;
    } catch (e) {
      requestDeleteAccountLoadingState.setError(1);
      requestDeleteAccountLoadingState.error =
          ApiErrorMapper.toFriendlyMessage(e);
      return false;
    } finally {
      requestDeleteAccountLoadingState.setLoadingStatus(
          ScreenState.FINISH, notifyListeners);
    }
  }


  /////////////////////////////////////////////Devices///////////////////////////

  Map<String, dynamic> deviceData = <String, dynamic>{};

  ////////////////////////////preferred payment method//////////////////////////
  DriverWalletSummary? driverWalletSummary;
  List<DriverWalletTransactionItem> driverWalletTransactions = [];
  LoadingState walletPaymentsLoadingState = LoadingState();

  Future<void> getDriverWalletPaymentsEndpoint() async {
    if (apiToken == null) return;
    walletPaymentsLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    try {
      final resp = await _apiService.getDriverWalletPayments(apiToken!);
      driverWalletSummary = DriverWalletSummary.fromJson(resp);

      var list = resp['transactions'] as List?;
      if (list != null) {
        driverWalletTransactions = list
            .map((p) => DriverWalletTransactionItem.fromJson(p))
            .toList();
      } else {
        driverWalletTransactions = [];
      }

      walletPaymentsLoadingState.setError(null);
      walletPaymentsLoadingState.error = null;
    } catch (e) {
      if (kDebugMode) {
        logDebug("getDriverWalletPaymentsEndpoint error: $e");
      }
      walletPaymentsLoadingState.setError(1);
      walletPaymentsLoadingState.error = "تعذر تحميل بيانات المحفظة، حاول مرة أخرى";
    } finally {
      walletPaymentsLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
    }
  }

  /////////////////////////////Trips/////////////////////////////////
  List<Trip> myTrips = [];
  
  // Centralized working status: 'active' or 'inactive'
  String _driverWorkingStatus = 'active';
  bool _canGoInactive = true;
  String? _inactiveBlockReason;

  bool get canGoInactive => _canGoInactive;
  String? get inactiveBlockReason => _inactiveBlockReason;

  bool isDriverActive() {
    return _driverWorkingStatus == 'active';
  }

  void setDriverWorkingStatus(String status, {bool? canInactive, String? blockReason}) async {
    if (status == 'active' || status == 'inactive') {
      _driverWorkingStatus = status;
    }
    if (canInactive != null) {
      _canGoInactive = canInactive;
    }
    if (blockReason != null) {
      _inactiveBlockReason = blockReason;
    }
    notifyListeners();
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString('workingStatus', _driverWorkingStatus);
  }

  Future<void> loadCachedWorkingStatus() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    String? status = prefs.getString('workingStatus');
    if (status != null) {
      _driverWorkingStatus = status;
      notifyListeners();
    } else {
      _driverWorkingStatus = 'active'; // fallback
    }
  }

  Future<bool> updateDriverWorkingStatus(String newStatus, {BuildContext? context}) async {
    if (apiToken == null) return false;
    
    if (newStatus == 'inactive' && !_canGoInactive) {
      String msg = _inactiveBlockReason ?? "لا يمكنك تغيير حالتك إلى غير نشط لوجود رحلة مجدولة لك اليوم.";
      Fluttertoast.showToast(
        msg: msg,
        toastLength: Toast.LENGTH_LONG,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: AppTheme.beepgoDarkNavy,
        textColor: Colors.white,
      );
      _driverWorkingStatus = 'active';
      notifyListeners();
      return false;
    }

    isActionLoading = true;
    notifyListeners();

    try {
      final resp = await _apiService.updateWorkingStatus(apiToken!, newStatus);
      
      if (resp['code'] == 'DRIVER_HAS_TRIPS_TODAY' || resp['can_go_inactive'] == false) {
        _driverWorkingStatus = 'active';
        _canGoInactive = false;
        _inactiveBlockReason = resp['inactive_block_reason']?.toString() ??
            resp['message']?.toString() ??
            "لا يمكنك تغيير حالتك إلى غير نشط لوجود رحلة مجدولة لك اليوم.";
        
        Fluttertoast.showToast(
          msg: _inactiveBlockReason!,
          toastLength: Toast.LENGTH_LONG,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: AppTheme.beepgoDarkNavy,
          textColor: Colors.white,
        );
        
        await getDriverDataFromServer();
        return false;
      }

      final backendStatus = resp['working_status']?.toString() ?? resp['current_active_status']?.toString() ?? newStatus;
      _driverWorkingStatus = backendStatus;
      if (resp['can_go_inactive'] != null) {
        _canGoInactive = resp['can_go_inactive'] is bool
            ? resp['can_go_inactive']
            : (resp['can_go_inactive'].toString() == 'true' || resp['can_go_inactive'] == 1);
      }
      if (resp['inactive_block_reason'] != null) {
        _inactiveBlockReason = resp['inactive_block_reason'].toString();
      }

      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString('workingStatus', backendStatus);
      await getDriverDataFromServer();
      notifyListeners();
      return true;
    } catch (e) {
      if (kDebugMode) {
        logDebug("Error updating working status: $e");
      }
      
      String errMsg = e.toString();
      if (errMsg.startsWith("Exception: ")) {
        errMsg = errMsg.substring("Exception: ".length);
      }
      
      Fluttertoast.showToast(
        msg: errMsg,
        toastLength: Toast.LENGTH_LONG,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: AppTheme.beepgoDarkNavy,
        textColor: Colors.white,
      );

      await getDriverDataFromServer();
      return false;
    } finally {
      isActionLoading = false;
      notifyListeners();
    }
  }
  
  // Trip execution local state variables
  final Map<int, String> _tripStatuses = {}; // tripId -> status
  final Map<int, int> _tripCurrentStopIndices = {}; // tripId -> currentStopIndex
  final Map<int, StopProgressionTracker> _tripProgressTrackers = {};
  final Map<int, int> _tripFetchRequestSequences = {};
  final Map<int, DateTime> _tripMovementStartTimes = {};

  StopProgressionTracker _trackerForTrip(int tripId) =>
      _tripProgressTrackers.putIfAbsent(tripId, () => StopProgressionTracker());

  int _nextTripFetchSequence(int tripId) {
    final next = (_tripFetchRequestSequences[tripId] ?? 0) + 1;
    _tripFetchRequestSequences[tripId] = next;
    return next;
  }

  Set<int> getCompletedStopIdsForTrip(int tripId) =>
      Set<int>.unmodifiable(_trackerForTrip(tripId).completedStopIds);

  Set<int> getCompletedDetailIdsForTrip(int tripId) =>
      Set<int>.unmodifiable(_trackerForTrip(tripId).completedDetailIds);

  Set<int> getDepartedDetailIdsForTrip(int tripId) =>
      Set<int>.unmodifiable(_trackerForTrip(tripId).departedDetailIds);

  int getMonotonicStopIndexFloor(int tripId) =>
      max(_tripCurrentStopIndices[tripId] ?? 0, _trackerForTrip(tripId).highestDetailIndex);

  String getTripStatus(int tripId, String? plannedDate, String? startTime) {
    if (_tripStatuses.containsKey(tripId)) {
      return _tripStatuses[tripId]!;
    }
    
    // Check local myTrips list first to hydrate from backend data
    for (var trip in myTrips) {
      if (trip.id == tripId) {
        if (trip.endedAt != null) {
          return 'completed';
        }
        if (trip.startedAt != null) {
          return 'moving_to_stop';
        }
      }
    }

    if (plannedDate != null) {
      final tripStart = Tools.safeParseTripDateTime(plannedDate, startTime);
      if (tripStart != null) {
        final now = DateTime.now();
        final diffInMinutes = tripStart.difference(now).inMinutes;
        if (diffInMinutes <= 30) {
          return 'ready_to_move';
        }
      }
    }
    return 'scheduled';
  }

  void updateTripStatus(int tripId, String status) {
    _tripStatuses[tripId] = status;
    if (status == 'moving_to_stop') {
      _tripMovementStartTimes[tripId] = DateTime.now();
    }
    notifyListeners();
  }

  int getTripCurrentStopIndex(int tripId) {
    final floor = getMonotonicStopIndexFloor(tripId);
    if (plannedTrip != null &&
        plannedTrip!.id == tripId &&
        plannedTrip!.plannedTripDetail != null &&
        plannedTrip!.plannedTripDetail!.isNotEmpty) {
      final resolvedIdx = StopProgressionHelper.resolveMonotonicStopIndex(
        plannedTrip!,
        completedStopIds: _trackerForTrip(tripId).completedStopIds,
        previousIndex: floor,
      );
      if (resolvedIdx >= floor) {
        _tripCurrentStopIndices[tripId] = resolvedIdx;
        return resolvedIdx;
      }
    }
    return floor;
  }

  LoadingState tripsLoadingState = LoadingState();

  bool nextStopChanged = false;
  Stop? previousReportedNextStop;
  //updateBusLocationEndpoint
  LoadingState updateBusLocationLoadingState = LoadingState();
  UpdateBusLocationResponse? updateBusLocationResponse;

  StreamSubscription<Position>? _backgroundTrackingStream;

  LocationSettings _buildActiveTripLocationSettings() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
        intervalDuration: const Duration(seconds: 5),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'BeepGo trip is active',
          notificationText: 'Location tracking is running',
          notificationChannelName: 'BeepGo Trip Tracking',
          notificationIcon: AndroidResource(
            name: 'ic_launcher',
            defType: 'mipmap',
          ),
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10,
    );
  }

  void _scheduleStreamRecovery(int tripId) {
    if (!_isTrackingExpectedForActiveTrip ||
        _activeTrackingTripId != tripId ||
        isGpsBlocked) {
      return;
    }
    if (_streamRecoveryTimer?.isActive ?? false) {
      return;
    }
    if (_streamRecoveryAttempts >= _maxStreamRecoveryAttempts) {
      if (kDebugMode) {
        logDebug("[Tracking Recovery] Max recovery attempts reached for trip $tripId; awaiting resume/service event.");
      }
      return;
    }

    final idx = _streamRecoveryAttempts < _streamRecoveryBackoffSeconds.length
        ? _streamRecoveryAttempts
        : _streamRecoveryBackoffSeconds.length - 1;
    final delaySeconds = _streamRecoveryBackoffSeconds[idx];
    _streamRecoveryAttempts++;

    if (kDebugMode) {
      logDebug("[Tracking Recovery] Scheduling restart #$_streamRecoveryAttempts in ${delaySeconds}s for trip $tripId");
    }

    _streamRecoveryTimer = Timer(Duration(seconds: delaySeconds), () {
      if (_isTrackingExpectedForActiveTrip &&
          _activeTrackingTripId == tripId &&
          !isGpsBlocked) {
        startBackgroundTracking(tripId, isRecovery: true);
      }
    });
  }

  void startBackgroundTracking(int tripId, {bool isRecovery = false}) async {
    _isTrackingExpectedForActiveTrip = true;
    _activeTrackingTripId = tripId;

    // Avoid tearing down a healthy active stream on routine trip-list refreshes
    if (!isRecovery &&
        _backgroundTrackingStream != null &&
        !_isTrackingStreamMissingOrStale()) {
      return;
    }

    if (_isStartingTracking && _activeTrackingTripId == tripId && !isRecovery) {
      return;
    }

    _isStartingTracking = true;
    final int sessionNonce = ++_trackingSessionNonce;
    _streamRecoveryTimer?.cancel();
    _streamRecoveryTimer = null;

    try {
      // Cancel any existing tracking stream first so duplicate subscriptions cannot accumulate
      if (_backgroundTrackingStream != null) {
        await _backgroundTrackingStream!.cancel();
        _backgroundTrackingStream = null;
      }

      // Check location permission and service state
      isLocationServiceEnabled = await Geolocator.isLocationServiceEnabled();
      locationPermissionStatus = await Geolocator.checkPermission();

      if (sessionNonce != _trackingSessionNonce ||
          !_isTrackingExpectedForActiveTrip ||
          _activeTrackingTripId != tripId) {
        return;
      }

      if (!isLocationServiceEnabled) {
        if (kDebugMode) {
          logDebug("[Tracking] Location services disabled.");
        }
        isGpsBlocked = true;
        notifyListeners();
        return;
      }

      if (locationPermissionStatus == LocationPermission.denied) {
        locationPermissionStatus = await Geolocator.requestPermission();
        if (sessionNonce != _trackingSessionNonce ||
            !_isTrackingExpectedForActiveTrip ||
            _activeTrackingTripId != tripId) {
          return;
        }
        if (locationPermissionStatus == LocationPermission.denied) {
          if (kDebugMode) {
            logDebug("[Tracking] Location permission denied.");
          }
          isGpsBlocked = true;
          notifyListeners();
          return;
        }
      }

      if (locationPermissionStatus == LocationPermission.deniedForever) {
        if (kDebugMode) {
          logDebug("[Tracking] Location permission permanently denied.");
        }
        isGpsBlocked = true;
        notifyListeners();
        return;
      }

      isGpsBlocked = false;
      notifyListeners();

      if (kDebugMode) {
        logDebug("[Tracking] Starting background location tracking for trip ID: $tripId (isRecovery: $isRecovery)");
      }

      // Seed fast last-known position if no recent position is cached yet
      if (_latestTrackedPosition == null) {
        try {
          final lastKnown = await Geolocator.getLastKnownPosition();
          if (lastKnown != null && sessionNonce == _trackingSessionNonce) {
            _latestTrackedPosition = lastKnown;
          }
        } catch (_) {}
      }

      // Send immediate initial position
      try {
        Position initialPos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
        );
        if (sessionNonce != _trackingSessionNonce ||
            !_isTrackingExpectedForActiveTrip ||
            _activeTrackingTripId != tripId) {
          return;
        }
        if (kDebugMode) {
          logDebug("[Tracking Initial Position] planned_trip_id=$tripId lat=${initialPos.latitude} lng=${initialPos.longitude}");
        }
        recordObservedPosition(initialPos);
        _lastGpsUploadTime = DateTime.now();
        updateBusLocationEndpoint(tripId, initialPos.latitude, initialPos.longitude, initialPos.speed);
      } catch (e) {
        if (kDebugMode) {
          logDebug("[Tracking Initial Position Error] $e");
        }
      }

      if (sessionNonce != _trackingSessionNonce ||
          !_isTrackingExpectedForActiveTrip ||
          _activeTrackingTripId != tripId) {
        return;
      }

      // Ensure app is in foreground (resumed) before starting a location foreground service
      final lifecycleState = WidgetsBinding.instance.lifecycleState;
      if (lifecycleState != null && lifecycleState != AppLifecycleState.resumed) {
        if (kDebugMode) {
          logDebug("[Tracking] Skipping FGS start while lifecycle=$lifecycleState; will recover on resume.");
        }
        _scheduleStreamRecovery(tripId);
        return;
      }

      // Start listening to geolocator stream with foreground notification configuration on Android
      final locationSettings = _buildActiveTripLocationSettings();

      try {
        _backgroundTrackingStream = Geolocator.getPositionStream(locationSettings: locationSettings)
            .listen(
          (Position position) {
            if (sessionNonce != _trackingSessionNonce ||
                !_isTrackingExpectedForActiveTrip ||
                _activeTrackingTripId != tripId) {
              return;
            }
            _streamRecoveryAttempts = 0;
            if (kDebugMode) {
              logDebug("[Tracking Update] planned_trip_id=$tripId lat=${position.latitude} lng=${position.longitude} speed=${position.speed}");
            }
            recordObservedPosition(position);
            _lastGpsUploadTime = DateTime.now();
            updateBusLocationEndpoint(tripId, position.latitude, position.longitude, position.speed);
          },
          onError: (err) {
            if (kDebugMode) {
              logDebug("[Tracking Error] $err");
            }
            if (sessionNonce != _trackingSessionNonce) return;
            final sub = _backgroundTrackingStream;
            _backgroundTrackingStream = null;
            sub?.cancel();
            _scheduleStreamRecovery(tripId);
          },
          onDone: () {
            if (kDebugMode) {
              logDebug("[Tracking Stream Done] trip=$tripId expected=$_isTrackingExpectedForActiveTrip");
            }
            if (sessionNonce != _trackingSessionNonce) return;
            _backgroundTrackingStream = null;
            _scheduleStreamRecovery(tripId);
          },
        );
      } catch (e) {
        if (kDebugMode) {
          logDebug("[Tracking FGS Start Error] trip=$tripId error=$e");
        }
        _backgroundTrackingStream = null;
        try {
          Fluttertoast.showToast(
            msg: 'تعذر تشغيل التتبع في الخلفية حالياً — الرحلة ما زالت نشطة.',
            toastLength: Toast.LENGTH_LONG,
          );
        } catch (_) {}
        _scheduleStreamRecovery(tripId);
      }

      // Stationary vehicle GPS heartbeat & stream/pending watchdog (every 30 seconds)
      _stationaryHeartbeatTimer?.cancel();
      _stationaryHeartbeatTimer = Timer.periodic(const Duration(seconds: 30), (timer) async {
        if (_activeTrackingTripId != tripId || !_isTrackingExpectedForActiveTrip) {
          timer.cancel();
          return;
        }

        if (_backgroundTrackingStream == null && !isGpsBlocked) {
          _scheduleStreamRecovery(tripId);
        }

        if (_pendingLocationUpdate != null && !_isLocationUploadInFlight) {
          _flushPendingLocationUpdate();
        }

        final now = DateTime.now();
        final bool recvStale = lastLocationReceivedAt == null ||
            now.difference(lastLocationReceivedAt!).inSeconds >= 60;
        final bool uploadStale = _lastGpsUploadTime == null ||
            now.difference(_lastGpsUploadTime!).inSeconds >= 60;

        if (!recvStale && !uploadStale) {
          return;
        }

        try {
          Position freshPos = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
          );
          if (_activeTrackingTripId != tripId || !_isTrackingExpectedForActiveTrip) {
            return;
          }
          recordObservedPosition(freshPos);
          _lastGpsUploadTime = DateTime.now();
          if (kDebugMode) {
            logDebug("[Stationary Heartbeat] planned_trip_id=$tripId lat=${freshPos.latitude} lng=${freshPos.longitude}");
          }
          updateBusLocationEndpoint(tripId, freshPos.latitude, freshPos.longitude, freshPos.speed);
        } catch (e) {
          if (kDebugMode) {
            logDebug("[Stationary Heartbeat Error] $e");
          }
        }
      });
    } catch (e) {
      if (kDebugMode) {
        logDebug("[Tracking Start Error] trip=$tripId error=$e");
      }
      try {
        Fluttertoast.showToast(
          msg: 'تعذر تشغيل تتبع الموقع حالياً — الرحلة ما زالت نشطة.',
          toastLength: Toast.LENGTH_LONG,
        );
      } catch (_) {}
      _scheduleStreamRecovery(tripId);
    } finally {
      if (sessionNonce == _trackingSessionNonce) {
        _isStartingTracking = false;
      }
    }
  }

  Future<void> stopBackgroundTracking({bool preserveTrackingState = false}) async {
    _trackingSessionNonce++;
    _isStartingTracking = false;

    _streamRecoveryTimer?.cancel();
    _streamRecoveryTimer = null;

    if (_stationaryHeartbeatTimer != null) {
      _stationaryHeartbeatTimer!.cancel();
      _stationaryHeartbeatTimer = null;
    }
    if (!preserveTrackingState) {
      _isTrackingExpectedForActiveTrip = false;
      _activeTrackingTripId = null;
      _pendingLocationUpdate = null;
      _uploadRetryAttempts = 0;
      _streamRecoveryAttempts = 0;
      _pendingUploadRetryTimer?.cancel();
      _pendingUploadRetryTimer = null;
    }
    if (_backgroundTrackingStream != null) {
      if (kDebugMode) {
        logDebug("[Tracking] Stopping background location tracking (preserveState: $preserveTrackingState).");
      }
      final sub = _backgroundTrackingStream;
      _backgroundTrackingStream = null;
      await sub!.cancel();
    }
  }

  Future<bool> startTripRedesign(int tripId) async {
    if (apiToken == null) return false;
    
    isActionLoading = true;
    notifyListeners();
    if (kDebugMode) {
      logDebug("[StartTrip UI] loading=true");
      logDebug("[StartTrip API] calling api/planned-trips/start-stop mode=1");
    }

    try {
      await _apiService.startEndTrip(apiToken!, tripId, 1);
      
      // Update local myTrips status
      for (int i = 0; i < myTrips.length; i++) {
        if (myTrips[i].id == tripId) {
          myTrips[i].startedAt = DateTime.now();
          break;
        }
      }

      if (kDebugMode) {
        logDebug("[StartTrip API Success] planned_trip_id=$tripId response=success");
        logDebug("[StartTrip UI] set status=moving_to_stop");
      }

      // Start tracking location (Non-blocking)
      if (kDebugMode) {
        logDebug("[Tracking] starting non-blocking");
      }
      startBackgroundTracking(tripId);
      
      return true;
    } catch (e) {
      if (kDebugMode) {
        logDebug("[Trip Action Start Error] planned_trip_id=$tripId error=$e");
      }
      rethrow;
    } finally {
      isActionLoading = false;
      notifyListeners();
      if (kDebugMode) {
        logDebug("[StartTrip UI] loading=false");
      }
    }
  }

  Future<TripHistoryResponse> getTripHistoryEndpoint(String type) async {
    if (apiToken == null) {
      apiToken = await _tokenStorage.readToken();
    }
    if (apiToken == null) throw Exception("unauthenticated");

    return await _apiService.getTripHistory(apiToken!, type);
  }

  /// Why the last end-trip call failed (shown to the driver), null after a success.
  String? lastEndTripError;

  Future<bool> endTripRedesign(int tripId) async {
    lastEndTripError = null;
    if (apiToken == null) return false;

    isActionLoading = true;
    notifyListeners();
    if (kDebugMode) {
      logDebug("[EndTrip UI] loading=true");
      logDebug("[EndTrip API] calling api/planned-trips/start-stop mode=0");
    }

    try {
      await _apiService.startEndTrip(apiToken!, tripId, 0);

      // Update local myTrips status
      for (int i = 0; i < myTrips.length; i++) {
        if (myTrips[i].id == tripId) {
          myTrips[i].endedAt = DateTime.now();
          break;
        }
      }

      if (kDebugMode) {
        logDebug("[EndTrip API Success] planned_trip_id=$tripId response=success");
        logDebug("[EndTrip UI] set status=completed");
      }

      // Stop tracking location (Non-blocking)
      if (kDebugMode) {
        logDebug("[Tracking] stopping non-blocking");
      }
      stopBackgroundTracking();

      // Refresh trips and driver info from server to maintain state consistency and handle restriction transition
      getDriverTripsEndpoint();
      getDriverDataFromServer();
      fetchDriverPerformance(force: true);

      return true;
    } catch (e) {
      if (kDebugMode) {
        logDebug("[Trip Action End Error] planned_trip_id=$tripId error=$e");
      }
      if (e is ApiException) {
        // older servers answer 404 when the line was suspended during the trip
        lastEndTripError = e.statusCode == 404
            ? "تعذر إنهاء الرحلة لأن الخط موقوف من الإدارة. تواصل مع العمليات لإغلاق الرحلة."
            : e.message;
      } else {
        lastEndTripError = "تعذر إنهاء الرحلة. تأكد من الاتصال بالإنترنت وحاول مرة أخرى.";
      }
      return false;
    } finally {
      isActionLoading = false;
      notifyListeners();
      if (kDebugMode) {
        logDebug("[EndTrip UI] loading=false");
      }
    }
  }

  // Navigation time to the current stop, sent with the location so the server can tell
  // the waiting passengers 5 minutes before the arrival.
  int? _navEtaSeconds;
  int? _navEtaDetailId;
  DateTime? _navEtaAt;

  void reportNavigationEta(int? detailId, double? seconds) {
    _navEtaDetailId = detailId;
    _navEtaSeconds = detailId == null ? null : seconds?.round();
    _navEtaAt = DateTime.now();
  }

  bool get _isNavEtaFresh =>
      _navEtaSeconds != null && _navEtaAt != null && DateTime.now().difference(_navEtaAt!).inSeconds <= 60;

  void updateBusLocationEndpoint(int? tripId, double? lat, double? lng, double? speed) {
    if (apiToken == null || tripId == null || lat == null || lng == null || speed == null) return;
    if (kDebugMode) {
      logDebug("[Tracking Send Location] planned_trip_id=$tripId lat=$lat lng=$lng speed=$speed");
    }

    // Coalesce to the LATEST position so connectivity outages never lose or replay stale locations
    _pendingLocationUpdate = _PendingLocationUpdate(
      tripId: tripId,
      lat: lat,
      lng: lng,
      speed: speed,
      capturedAt: DateTime.now(),
    );
    _pendingUploadRetryTimer?.cancel();
    _pendingUploadRetryTimer = null;

    _flushPendingLocationUpdate();
  }

  void _schedulePendingUploadRetry() {
    if (_pendingLocationUpdate == null || apiToken == null) return;
    if (_pendingUploadRetryTimer?.isActive ?? false) return;
    if (_uploadRetryAttempts >= _maxUploadRetryAttempts) {
      if (kDebugMode) {
        logDebug("[Tracking Upload] Max retry attempts reached; will flush on next GPS/connectivity/resume event.");
      }
      return;
    }

    final idx = _uploadRetryAttempts < _uploadRetryBackoffSeconds.length
        ? _uploadRetryAttempts
        : _uploadRetryBackoffSeconds.length - 1;
    final delaySeconds = _uploadRetryBackoffSeconds[idx];
    _uploadRetryAttempts++;

    if (kDebugMode) {
      logDebug("[Tracking Upload] Scheduling pending location retry #$_uploadRetryAttempts in ${delaySeconds}s");
    }

    _pendingUploadRetryTimer = Timer(Duration(seconds: delaySeconds), () {
      _flushPendingLocationUpdate();
    });
  }

  Future<void> _flushPendingLocationUpdate() async {
    if (_isLocationUploadInFlight || apiToken == null) return;
    final pending = _pendingLocationUpdate;
    if (pending == null) return;

    // Drop stale updates belonging to a trip that is no longer active
    if (_activeTrackingTripId != null && pending.tripId != _activeTrackingTripId) {
      _pendingLocationUpdate = null;
      return;
    }

    _pendingLocationUpdate = null;
    _isLocationUploadInFlight = true;
    // Location uploads run every few seconds while driving; no screen shows their loading
    // state, so update it without notifyListeners (that rebuilt the whole app twice per upload
    // and made the map sluggish on long trips). Real changes (next stop, cancellation) still notify.
    updateBusLocationLoadingState.loadState = ScreenState.LOADING;

    bool uploadSucceeded = false;
    try {
      final resp = await _apiService.updateBusLocation(
        apiToken!,
        pending.tripId,
        pending.lat,
        pending.lng,
        pending.speed,
        etaSeconds: _isNavEtaFresh ? _navEtaSeconds : null,
        etaDetailId: _isNavEtaFresh ? _navEtaDetailId : null,
      );
      uploadSucceeded = true;
      lastLocationUploadSuccessAt = DateTime.now();
      _uploadRetryAttempts = 0;
      _pendingUploadRetryTimer?.cancel();
      _pendingUploadRetryTimer = null;

      updateBusLocationResponse = resp;
      if (kDebugMode) {
        logDebug("[Tracking API Response] planned_trip_id=${pending.tripId} success=${resp.success} distanceToNextStop=${resp.distanceToNextStop} nextStop=${resp.nextStop?.name}");
      }
      if (resp.nextStop != null) {
        if (previousReportedNextStop != null && previousReportedNextStop!.id != resp.nextStop!.id) {
          nextStopChanged = true;
        }
        previousReportedNextStop = resp.nextStop;
      }
      updateBusLocationLoadingState.setError(null);
    } catch (e) {
      if (kDebugMode) {
        logDebug("[Tracking Upload Error] planned_trip_id=${pending.tripId} error=$e");
      }
      final LocationUploadException? terminatedLocErr = e is LocationUploadException &&
              (e.code == 'TRIP_CANCELLED' ||
                  e.statusCode == 403 ||
                  e.statusCode == 404 ||
                  (e.statusCode == 422 && e.message.contains('ملغاة')))
          ? e
          : null;
      if (terminatedLocErr != null) {
        _recordTripTermination(
          pending.tripId,
          cause: terminatedLocErr.code ?? 'TRIP_CANCELLED',
          reasonText: terminatedLocErr.message,
        );
        // DP-2 §6.3: Stop background tracking for this trip and do NOT retry points
        await stopBackgroundTracking();
        notifyListeners();
      } else {
        final bool nonRetryable = e is LocationUploadException && !e.isRetryable;
        if (!nonRetryable) {
          // Retain ONLY if no newer position arrived while this request was in flight
          _pendingLocationUpdate ??= pending;
          _schedulePendingUploadRetry();
        }
        await onError(e, updateBusLocationLoadingState);
      }
    } finally {
      _isLocationUploadInFlight = false;
      updateBusLocationLoadingState.loadState = ScreenState.FINISH;

      // If a newer position arrived while this request was in flight and succeeded, send it immediately
      if (uploadSucceeded && _pendingLocationUpdate != null) {
        _flushPendingLocationUpdate();
      }
    }
  }

  Future<void> getDriverTripsEndpoint() {
    if (apiToken == null) return Future.value();
    TripReadinessAlarmService().setApiService(
      _apiService,
      apiToken!,
      driverId: currentUser?.id,
    );
    myTrips = [];
    notifyListeners();

    final completer = Completer<void>();
    final future = _apiService.getDriverTrips(apiToken!);
    future.then((_) {}, onError: (_) {
      if (!completer.isCompleted) {
        completer.complete();
      }
    });

    callEndpoint(future, tripsLoadingState, notifyListeners,
        (resp) async {
      try {
        final List<Trip> rawList = resp.items ?? [];
        final int apiReturnedCount = rawList.length;

        final filteredList = rawList.where((element) {
          final isDeletedField = element.isDeleted == true ||
              element.deletedAt != null ||
              element.trashed == true ||
              element.archived == true ||
              element.cancelled == true ||
              element.status == 'deleted' ||
              element.status == 'cancelled';
          
          if (isDeletedField) {
            logDebug("[Filtered Deleted Trip] id=${element.id} planned_date=${element.plannedDate} status=${element.status} deleted_at=${element.deletedAt} reason=API marked deleted/cancelled");
          }
          return !isDeletedField;
        }).toList();

        final int afterDeletedFilterCount = filteredList.length;
        final int deletedTripsFilteredCount = apiReturnedCount - afterDeletedFilterCount;

        final List<Trip> finalFiltered = filteredList.where((element) {
          if (element.plannedDate == null) return false;
          DateTime? plannedDate = Tools.safeParseTripDateTime(element.plannedDate, null);
          if (plannedDate == null) return false;
          DateTime now = TripReadinessAlarmService().clock().subtract(const Duration(days: 1));
          return plannedDate.isAfter(now);
        }).toList();

        myTrips = finalFiltered;

        // Hydrate trip statuses from backend data
        for (var trip in myTrips) {
          if (trip.endedAt != null) {
            _tripStatuses[trip.id!] = 'completed';
          } else if (trip.startedAt != null) {
            _tripStatuses[trip.id!] = 'moving_to_stop';
            if (_tripMovementStartTimes[trip.id!] == null) {
              _tripMovementStartTimes[trip.id!] = trip.startedAt ?? DateTime.now();
            }
          }
        }

        // Resume background tracking if a trip is already started but not ended
        try {
          final activeTrip = myTrips.firstWhere((t) => t.startedAt != null && t.endedAt == null);
          startBackgroundTracking(activeTrip.id!);
        } catch (_) {
          // No active running trip
        }

        logDebug("[Trips Refresh Check] apiReturnedCount=$apiReturnedCount afterDeletedFilterCount=$afterDeletedFilterCount visibleTripsCount=${myTrips.length} deletedTripsFilteredCount=$deletedTripsFilteredCount source=api/vm.myTrips containsDeletedTrips=${deletedTripsFilteredCount > 0}");

        if (apiToken != null) {
          TripReadinessAlarmService().setApiService(
            _apiService,
            apiToken!,
            driverId: currentUser?.id,
          );
        }
        await TripReadinessAlarmService().syncAlarmsForTrips(myTrips);

        lastSuccessfulTripSyncAt = DateTime.now();
        tripsLoadingState.setError(null);
        notifyListeners();
      } finally {
        if (!completer.isCompleted) {
          completer.complete();
        }
      }
    });

    return completer.future;
  }

  void _syncTripInMyTrips(Trip freshTrip, {bool notify = true}) {
    if (freshTrip.id == null) return;
    final index = myTrips.indexWhere((t) => t.id == freshTrip.id);
    if (index != -1) {
      myTrips[index] = freshTrip;
      if (notify) {
        notifyListeners();
      }
    }
  }

  // Station Passenger Management
  PassengerManifest? activeManifest;
  int? _activeManifestTripId;
  bool _isInternalNavigationActive = false;
  final Map<int, Future<Trip?>> _inFlightQuietTripFetches = {};
  final Map<int, Future<void>> _inFlightManifestFetches = {};
  LoadingState manifestLoadingState = LoadingState();
  final Set<int> passengerActionLoadingIds = {};
  final Set<String> bulkAlightingStopKeys = {};

  bool get isInternalNavigationActive => _isInternalNavigationActive;

  void setInternalNavigationActive(
    bool active, {
    int? tripId,
    bool fetchManifestIfLeaving = true,
  }) {
    final wasActive = _isInternalNavigationActive;
    _isInternalNavigationActive = active;
    if (wasActive && !active && fetchManifestIfLeaving) {
      final targetTripId = tripId ?? plannedTrip?.id;
      final bool isEndedOrCancelled =
          plannedTrip != null && (plannedTrip!.endedAt != null || (plannedTrip!.cancelled ?? false));
      if (targetTripId != null && !isEndedOrCancelled) {
        fetchPassengerManifest(targetTripId, force: true);
      }
    }
  }

  void clearManifest() {
    activeManifest = null;
    _activeManifestTripId = null;
    manifestLoadingState.setError(null);
    manifestLoadingState.error = null;
    manifestLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
    notifyListeners();
  }

  Future<void> fetchPassengerManifest(int? plannedTripId, {bool force = false}) async {
    if (apiToken == null || plannedTripId == null) {
      clearManifest();
      return;
    }

    if (plannedTrip != null && plannedTrip!.id != plannedTripId) {
      clearManifest();
    }
    if (plannedTrip != null && (plannedTrip!.endedAt != null || (plannedTrip!.cancelled ?? false))) {
      clearManifest();
      return;
    }

    if (!force && _inFlightManifestFetches.containsKey(plannedTripId)) {
      return _inFlightManifestFetches[plannedTripId];
    }

    Future<void> run() async {
      NavigationPerfCounters.instance.recordPassengerRefresh();
      manifestLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
      try {
        final manifest = await _apiService.getPassengerManifest(apiToken!, plannedTripId);
        activeManifest = manifest;
        _activeManifestTripId = plannedTripId;
        manifestLoadingState.setError(null);
        manifestLoadingState.error = null;
        manifestLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
      } catch (e) {
        // Manifest error is handled gracefully within section scope, leaving current trip intact
        activeManifest = null;
        _activeManifestTripId = null;
        manifestLoadingState.setError(1);
        manifestLoadingState.error = ApiErrorMapper.toFriendlyMessage(e);
        manifestLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
      } finally {
        notifyListeners();
      }
    }

    final future = run();
    _inFlightManifestFetches[plannedTripId] = future;
    try {
      await future;
    } finally {
      if (identical(_inFlightManifestFetches[plannedTripId], future)) {
        _inFlightManifestFetches.remove(plannedTripId);
      }
    }
  }

  Future<bool> markPassengerBoarded(int reservationId, int plannedTripId) async {
    if (apiToken == null) return false;
    if (passengerActionLoadingIds.contains(reservationId)) return false; // Double-tap protection

    passengerActionLoadingIds.add(reservationId);
    notifyListeners();

    try {
      final resp = await _apiService.updatePassengerBoardingStatus(apiToken!, reservationId, true);
      await fetchPassengerManifest(plannedTripId, force: true);
      await fetchPlannedTripDetailsQuietly(plannedTripId, forceFresh: true);
      return resp['success'] == true || resp['boarding_status'] == 'boarded' || resp['message'] != null;
    } catch (e) {
      String msg = ApiErrorMapper.toFriendlyMessage(e);
      Fluttertoast.showToast(msg: msg, backgroundColor: Colors.red, textColor: Colors.white);
      return false;
    } finally {
      passengerActionLoadingIds.remove(reservationId);
      notifyListeners();
    }
  }

  Future<bool> markPassengerNoShow(int reservationId, int plannedTripId, String reasonCode, String? reasonText) async {
    if (apiToken == null) return false;
    if (passengerActionLoadingIds.contains(reservationId)) return false; // Double-tap protection

    passengerActionLoadingIds.add(reservationId);
    notifyListeners();

    try {
      final resp = await _apiService.markNoShow(apiToken!, reservationId, reasonCode, reasonText);
      await fetchPassengerManifest(plannedTripId, force: true);
      await fetchPlannedTripDetailsQuietly(plannedTripId, forceFresh: true);
      return resp['success'] == true || resp['boarding_status'] == 'no_show';
    } catch (e) {
      if (e is ApiException && e.code == 'NO_SHOW_BEFORE_WAIT_END') {
        Fluttertoast.showToast(
          msg: e.message,
          toastLength: Toast.LENGTH_LONG,
          backgroundColor: const Color(0xFFD97706),
          textColor: Colors.white,
        );
        await fetchPassengerManifest(plannedTripId, force: true);
        return false;
      }
      String msg = ApiErrorMapper.toFriendlyMessage(e);
      Fluttertoast.showToast(msg: msg, backgroundColor: Colors.red, textColor: Colors.white);
      return false;
    } finally {
      passengerActionLoadingIds.remove(reservationId);
      notifyListeners();
    }
  }

  Future<bool> collectPassengerCash(int reservationId, int plannedTripId) async {
    if (apiToken == null) return false;
    if (passengerActionLoadingIds.contains(reservationId)) return false; // Double-tap protection

    // Prevent duplicate cash submission if the current manifest already shows collected
    final manifest = activeManifest;
    if (manifest != null) {
      for (final item in manifest.passengers) {
        if (item.reservationId == reservationId &&
            (item.payment.cashCollected || !item.actions.canCollectCash)) {
          return true;
        }
      }
    }

    passengerActionLoadingIds.add(reservationId);
    notifyListeners();

    try {
      final resp = await _apiService.collectCash(apiToken!, reservationId);
      await fetchPassengerManifest(plannedTripId, force: true);
      await fetchPlannedTripDetailsQuietly(plannedTripId, forceFresh: true);
      return resp['success'] == true || resp['paid_price'] != null;
    } catch (e) {
      String msg = ApiErrorMapper.toFriendlyMessage(e);
      Fluttertoast.showToast(msg: msg, backgroundColor: Colors.red, textColor: Colors.white);
      return false;
    } finally {
      passengerActionLoadingIds.remove(reservationId);
      notifyListeners();
    }
  }

  Future<bool> markPassengerAlighted(int reservationId, int plannedTripId) async {
    if (apiToken == null) return false;
    if (passengerActionLoadingIds.contains(reservationId)) return false; // Double-tap protection

    passengerActionLoadingIds.add(reservationId);
    notifyListeners();

    try {
      final resp = await _apiService.markAlighted(apiToken!, reservationId);
      await fetchPassengerManifest(plannedTripId, force: true);
      await fetchPlannedTripDetailsQuietly(plannedTripId, forceFresh: true);
      return resp['success'] == true || resp['data']?['alighting_status'] == 'alighted';
    } catch (e) {
      String msg = ApiErrorMapper.toFriendlyMessage(e);
      Fluttertoast.showToast(msg: msg, backgroundColor: Colors.red, textColor: Colors.white);
      return false;
    } finally {
      passengerActionLoadingIds.remove(reservationId);
      notifyListeners();
    }
  }

  Future<bool> bulkMarkPassengersAlighted(int plannedTripId, int stopId) async {
    if (apiToken == null) return false;
    final key = '$plannedTripId:$stopId';
    if (bulkAlightingStopKeys.contains(key)) return false;

    bulkAlightingStopKeys.add(key);
    notifyListeners();

    try {
      final resp = await _apiService.bulkMarkAlighted(apiToken!, plannedTripId, stopId);
      await fetchPassengerManifest(plannedTripId, force: true);
      await fetchPlannedTripDetailsQuietly(plannedTripId, forceFresh: true);
      return resp['success'] == true;
    } catch (e) {
      String msg = ApiErrorMapper.toFriendlyMessage(e);
      Fluttertoast.showToast(msg: msg, backgroundColor: Colors.red, textColor: Colors.white);
      return false;
    } finally {
      bulkAlightingStopKeys.remove(key);
      notifyListeners();
    }
  }

  /// Applies a fetched trip snapshot only if its async sequence and stop progression
  /// are monotonic relative to previously accepted state for that trip.
  ({Trip trip, bool meaningfulChange}) _applyMonotonicTripSnapshot(
    Trip trip, {
    int? requestSequence,
    bool forcePassengerRefresh = false,
  }) {
    final tripId = trip.id;
    if (tripId != null) {
      final tracker = _trackerForTrip(tripId);
      if (!tracker.shouldAcceptUpdate(trip: trip, requestSequence: requestSequence)) {
        if (plannedTrip != null && plannedTrip!.id == tripId) {
          return (trip: plannedTrip!, meaningfulChange: false);
        }
        return (trip: trip, meaningfulChange: false);
      }
      tracker.recordAndResolve(trip: trip, requestSequence: requestSequence);
      final currentFloor = _tripCurrentStopIndices[tripId] ?? 0;
      if (tracker.highestDetailIndex > currentFloor) {
        _tripCurrentStopIndices[tripId] = tracker.highestDetailIndex;
      }
    }

    final Trip? previousSnapshot = (plannedTrip != null && plannedTrip!.id == trip.id)
        ? plannedTrip
        : null;
    final bool meaningfulChange = previousSnapshot == null ||
        TripSnapshotComparator.hasMeaningfulChange(previousSnapshot, trip);

    if (plannedTrip != null && plannedTrip!.id != trip.id) {
      clearManifest();
    }
    plannedTrip = trip;
    _syncTripInMyTrips(trip, notify: false);

    if (trip.endedAt != null || (trip.cancelled ?? false)) {
      clearManifest();
    } else {
      final bool hasLoadedManifestForTrip =
          activeManifest != null && _activeManifestTripId == trip.id;
      final bool shouldRefreshManifest = NavigationRefreshPolicy.shouldRefreshPassengerManifest(
        isInternalNavigationActive: _isInternalNavigationActive,
        hasLoadedManifestForTrip: hasLoadedManifestForTrip,
        previousTrip: previousSnapshot,
        nextTrip: trip,
        forceRefresh: forcePassengerRefresh,
      );
      if (shouldRefreshManifest) {
        fetchPassengerManifest(trip.id, force: forcePassengerRefresh);
      } else if (_isInternalNavigationActive) {
        NavigationPerfCounters.instance.recordPassengerRefreshSkipped();
      }
    }
    return (trip: trip, meaningfulChange: meaningfulChange);
  }

  //getTripDetailsEndpoint
  LoadingState plannedTripDetailsLoadingState = LoadingState();
  Trip? plannedTrip;
  void getPlannedTripDetailsEndpoint(int? tripId) {
    if (apiToken == null) return;
    if (plannedTrip != null && plannedTrip!.id != tripId) {
      clearManifest();
    }
    final int? requestSeq = tripId != null ? _nextTripFetchSequence(tripId) : null;
    NavigationPerfCounters.instance.recordLifecycleFetch();
    callEndpoint(_apiService.getPlannedTripDetails(apiToken!, tripId),
        plannedTripDetailsLoadingState, notifyListeners,
            (resp) {
          if (resp != null) {
            lastSuccessfulTripSyncAt = DateTime.now();
            _applyMonotonicTripSnapshot(
              resp,
              requestSequence: requestSeq,
              forcePassengerRefresh: true,
            );
          } else {
            plannedTrip = null;
            clearManifest();
          }
          plannedTripDetailsLoadingState.setError(null);
        });
  }

  Future<Trip?> fetchPlannedTripDetailsQuietly(
    int? tripId, {
    bool forceFresh = false,
  }) async {
    if (apiToken == null || tripId == null) return null;

    if (!forceFresh && _inFlightQuietTripFetches.containsKey(tripId)) {
      NavigationPerfCounters.instance.recordLifecycleCoalesced();
      return _inFlightQuietTripFetches[tripId];
    }

    Future<Trip?> run() async {
      final int requestSeq = _nextTripFetchSequence(tripId);
      NavigationPerfCounters.instance.recordLifecycleFetch();
      try {
        final trip = await _apiService.getPlannedTripDetails(apiToken!, tripId);
        lastSuccessfulTripSyncAt = DateTime.now();
        final result = _applyMonotonicTripSnapshot(
          trip,
          requestSequence: requestSeq,
          forcePassengerRefresh: forceFresh,
        );
        if (result.meaningfulChange) {
          notifyListeners();
        }
        return result.trip;
      } catch (e) {
        if (e is ApiException && (e.statusCode == 403 || e.statusCode == 404)) {
          // DP-2 §6.2 & §6.3: Trip unassigned or no longer accessible -> stop tracking and signal exit
          _recordTripTermination(
            tripId,
            cause: e.statusCode == 403 ? 'unassigned' : 'not_found',
            reasonText: e.message.isNotEmpty
                ? e.message
                : 'لم تعد هذه الرحلة مسندة إليك.',
          );
          if (_activeTrackingTripId == tripId) {
            await stopBackgroundTracking();
          }
          notifyListeners();
        }
        if (kDebugMode) {
          logDebug("Error quietly fetching planned trip details: $e");
        }
        return null;
      }
    }

    final future = run();
    _inFlightQuietTripFetches[tripId] = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightQuietTripFetches[tripId], future)) {
        _inFlightQuietTripFetches.remove(tripId);
      }
    }
  }

  Future<Map<String, dynamic>> sendLateStartRequest(int plannedTripId) async {
    if (apiToken == null) return {'success': false, 'message': 'Unauthenticated'};
    isActionLoading = true;
    notifyListeners();
    try {
      final res = await _apiService.storeLateStartRequest(apiToken!, plannedTripId);
      await fetchPlannedTripDetailsQuietly(plannedTripId, forceFresh: true);
      return res;
    } catch (e) {
      return {'success': false, 'message': e.toString()};
    } finally {
      isActionLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> confirmArrivalEndpoint(
    int plannedTripId,
    double lat,
    double lng, {
    int? plannedTripDetailId,
  }) async {
    if (apiToken == null) return {'success': false, 'message': 'Unauthenticated'};
    isActionLoading = true;
    notifyListeners();
    try {
      final res = await _apiService.confirmArrival(
        apiToken!,
        plannedTripId,
        lat,
        lng,
        plannedTripDetailId: plannedTripDetailId,
      );
      await fetchPlannedTripDetailsQuietly(plannedTripId, forceFresh: true);
      await fetchPassengerManifest(plannedTripId, force: true);
      return res;
    } catch (e) {
      if (e is ApiException) {
        final bodyMap = (e.body is Map) ? Map<String, dynamic>.from(e.body as Map) : null;
        if (e.code == 'ARRIVAL_DETAIL_ID_REQUIRED' ||
            e.code == 'ARRIVAL_TARGET_MISMATCH' ||
            e.code == 'STOP_DEPARTURE_REQUIRED') {
          try {
            await fetchPlannedTripDetailsQuietly(plannedTripId, forceFresh: true);
          } catch (_) {}
        }
        return {
          'success': false,
          'message': e.message,
          'code': e.code,
          'statusCode': e.statusCode,
          'body': bodyMap ?? e.body,
          'pending_count': bodyMap?['pending_count'],
          'alighting_pending_count': bodyMap?['alighting_pending_count'],
          'uncollected_cash_count': bodyMap?['uncollected_cash_count'],
          'uncollected_cash_amount': bodyMap?['uncollected_cash_amount'],
          'blocker_codes': bodyMap?['blocker_codes'],
          'blocker_reasons': bodyMap?['blocker_reasons'],
        };
      }
      String msg = e.toString();
      if (msg.startsWith("Exception: ")) {
        msg = msg.substring("Exception: ".length);
      }
      return {'success': false, 'message': msg};
    } finally {
      isActionLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> departStopEndpoint({
    required int plannedTripId,
    required int plannedTripDetailId,
    required String requestId,
    int? stopId,
  }) async {
    if (apiToken == null) return {'success': false, 'message': 'Unauthenticated'};
    isActionLoading = true;
    notifyListeners();
    try {
      final res = await _apiService.departStop(
        apiToken!,
        plannedTripId: plannedTripId,
        plannedTripDetailId: plannedTripDetailId,
        requestId: requestId,
      );
      if (res['success'] == true) {
        _trackerForTrip(plannedTripId).recordDepartedDetail(
          plannedTripDetailId,
          stopId: stopId,
        );
        if (res['trip'] is Map) {
          final parsedTrip = Trip.fromJson(Map<String, dynamic>.from(res['trip'] as Map));
          _applyMonotonicTripSnapshot(
            parsedTrip,
            requestSequence: _nextTripFetchSequence(plannedTripId),
            forcePassengerRefresh: true,
          );
        }
        await fetchPlannedTripDetailsQuietly(plannedTripId, forceFresh: true);
      }
      return res;
    } catch (e) {
      if (e is ApiException) {
        final bodyMap = (e.body is Map) ? Map<String, dynamic>.from(e.body as Map) : null;
        return {
          'success': false,
          'message': e.message,
          'code': e.code,
          'statusCode': e.statusCode,
          'body': bodyMap ?? e.body,
          'pending_count': bodyMap?['pending_count'],
          'alighting_pending_count': bodyMap?['alighting_pending_count'],
          'uncollected_cash_count': bodyMap?['uncollected_cash_count'],
          'uncollected_cash_amount': bodyMap?['uncollected_cash_amount'],
          'blocker_codes': bodyMap?['blocker_codes'],
          'blocker_reasons': bodyMap?['blocker_reasons'],
        };
      }
      return {'success': false, 'message': ApiErrorMapper.toFriendlyMessage(e)};
    } finally {
      isActionLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> withdrawSkipRequestEndpoint(
    int requestId, {
    int? plannedTripId,
  }) async {
    if (apiToken == null) return {'success': false, 'message': 'Unauthenticated'};
    isActionLoading = true;
    notifyListeners();
    try {
      final res = await _apiService.withdrawSkipRequest(apiToken!, requestId);
      if (plannedTripId != null) {
        await fetchPlannedTripDetailsQuietly(plannedTripId, forceFresh: true);
      }
      return res;
    } catch (e) {
      if (e is ApiException) {
        return {
          'success': false,
          'message': e.message,
          'code': e.code,
          'statusCode': e.statusCode,
        };
      }
      return {'success': false, 'message': ApiErrorMapper.toFriendlyMessage(e)};
    } finally {
      isActionLoading = false;
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> acknowledgeSkipRequestEndpoint(
    int requestId, {
    int? plannedTripId,
  }) async {
    if (apiToken == null) return {'success': false, 'message': 'Unauthenticated'};
    try {
      final res = await _apiService.acknowledgeSkipRequest(apiToken!, requestId);
      if (plannedTripId != null) {
        await fetchPlannedTripDetailsQuietly(plannedTripId, forceFresh: true);
      }
      return res;
    } catch (e) {
      return {'success': false, 'message': ApiErrorMapper.toFriendlyMessage(e)};
    }
  }

  Future<Map<String, dynamic>> skipCurrentStopEndpoint({
    required int plannedTripId,
    int? plannedTripDetailId,
    int? stopId,
    required String reasonCode,
    String? reasonText,
    required double lat,
    required double lng,
    required String photoPath,
    String? clientRequestId,
  }) async {
    if (apiToken == null) return {'success': false, 'message': 'Unauthenticated'};
    isActionLoading = true;
    notifyListeners();
    try {
      final res = await _apiService.skipCurrentStop(
        apiToken!,
        plannedTripId: plannedTripId,
        plannedTripDetailId: plannedTripDetailId,
        stopId: stopId,
        reasonCode: reasonCode,
        reasonText: reasonText,
        lat: lat,
        lng: lng,
        photoPath: photoPath,
        clientRequestId: clientRequestId,
      );
      await fetchPlannedTripDetailsQuietly(plannedTripId, forceFresh: true);
      await fetchPassengerManifest(plannedTripId, force: true);
      getDriverTripsEndpoint();
      return res;
    } catch (e) {
      if (e is ApiException) {
        final bodyMap = (e.body is Map) ? Map<String, dynamic>.from(e.body as Map) : null;
        if (e.code == 'STOP_ALREADY_SKIPPED' ||
            e.code == 'FINAL_STOP_SKIPPED_REQUIRES_OPERATIONS_REVIEW') {
          try {
            await fetchPlannedTripDetailsQuietly(plannedTripId, forceFresh: true);
            getDriverTripsEndpoint();
          } catch (_) {}
        }
        return {
          'success': false,
          'message': e.message,
          'code': e.code,
          'statusCode': e.statusCode,
          'body': bodyMap ?? e.body,
        };
      }
      String msg = e.toString();
      if (msg.startsWith("Exception: ")) {
        msg = msg.substring("Exception: ".length);
      }
      return {'success': false, 'message': msg};
    } finally {
      isActionLoading = false;
      notifyListeners();
    }
  }

  //getCurrentLocation
  Future<Position> getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Test if location services are enabled.
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // Location services are not enabled don't continue
      // accessing the position and request users of the
      // App to enable the location services.
      return Future.error('Location services are disabled.');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        // Permissions are denied, next time you could try
        // requesting permissions again (this is also where
        // Android's shouldShowRequestPermissionRationale
        // returned true. According to Android guidelines
        // your App should show an explanatory UI now.
        return Future.error('Location permissions are denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      // Permissions are denied forever, handle appropriately.
      return Future.error(
          'Location permissions are permanently denied, we cannot request permissions.');
    }

    // When we reach here, permissions are granted and we can
    // continue accessing the position of the device.
    return await Geolocator.getCurrentPosition();
  }

  //calculateDistance
  double calculateDistance(double lat1, double lng1, double lat2, double lng2) {
    double distanceInMeters = Geolocator.distanceBetween(lat1, lng1, lat2, lng2);
    return distanceInMeters;
  }
  ////////////////////////verify otp//////////////////////////////////////////
  LoadingState verifyOtpLoadingState = LoadingState();
  Future<bool?> verifyOtpEndpoint(String? otp) async {
    if (apiToken == null) return null;

    verifyOtpLoadingState.setError(null);
    verifyOtpLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    bool? verified = await _apiService.verifyOtp(apiToken!, otp).catchError((e) async {
      await onError(e, verifyOtpLoadingState);
      return null;
    });
    if (verified != null && verified) {
      setOtpRequired(false);
      await isUserLoggedIn();
      String? t = await getApiToken();
      isLoggedIn = (t != null);
      verifyOtpLoadingState.setError(null);
      verifyOtpLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
      return true;
    }
    else {
      verifyOtpLoadingState.setError(1);
      verifyOtpLoadingState.error = "Invalid OTP";
      verifyOtpLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
      return false;
    }
  }

  List<MyNotification> notificationsList = [];

  LoadingState notificationsLoadingState = LoadingState();
  int unseenNotificationsCount = 0;
  void getNotificationsEndpoint() { // Gets unread notifications
    if (apiToken == null) return;

    callEndpoint(_apiService.getNotifications(apiToken!),
        notificationsLoadingState, notifyListeners, (resp) {
          notificationsList = resp.items;
          //update unseenNotificationsCount
          unseenNotificationsCount = 0;
          for (int i = 0; i < notificationsList.length; i++) {
            if (notificationsList[i].seen == 0) {
              unseenNotificationsCount++;
            }
          }
          notificationsLoadingState.setError(null);
          notifyListeners();
        });
  }

  void addNewUnseenNotification(PushNotification notification) { //Add unseen notifications
    MyNotification n = MyNotification(
        message: notification.body,
        createdAt: DateFormat("yyyy-MM-dd hh:mm aa").format(DateTime.now()),
        seen: 0,
        id: notification.id != null ? int.parse(notification.id!) : null);
    notificationsList.insert(0, n);
    unseenNotificationsCount++;
    notifyListeners();
  }

  LoadingState markAllAsSeenNotificationsLoadingState = LoadingState();

  void markAllNotificationsAsReadEndpoint() { //Mark all notifications as read
    if (apiToken == null) return;

    callEndpoint(_apiService.markAllNotificationAsSeen(apiToken!),
        markAllAsSeenNotificationsLoadingState, notifyListeners, (_) {
          markAllAsSeenNotificationsLoadingState.setError(null);
          for (int i = 0; i < notificationsList.length; i++) {
            notificationsList[i].seen = 1;
          }
          unseenNotificationsCount = 0;
          notifyListeners();
        });
  }

  LoadingState markNotificationSeenLoadingState = LoadingState();
  void markNotificationEndpoint(int notificationIdx, int id) {
    // Mark notification as read
    if (apiToken == null) return;
    callEndpoint(_apiService.markNotificationAsSeen(apiToken!, id),
        markNotificationSeenLoadingState,
        notifyListeners, (_) {
          markNotificationSeenLoadingState.setError(null);
          notificationsList[notificationIdx].seen = 1;
          unseenNotificationsCount--;
          notifyListeners();
        });
  }

  /////////////////////Pay//////////////////////////////////////
  //fetch all previous payments
  List<PaymentInfo> payments = [];
  LoadingState paymentsLoadingState = LoadingState();
  void getPaymentsEndpoint() {
    if (apiToken == null) return;

    settings ??= Setting();

    callEndpoint(_apiService.getWalletPayments(apiToken!), paymentsLoadingState, notifyListeners,
            (resp) {
              if (resp.success) {
                payments = resp.items;
                var oldUser = currentUser;
                oldUser!.wallet = resp.walletBalance;
                settings?.currencyCode = resp.currencyCode;
                currentUser = oldUser;
                paymentsLoadingState.setError(null);
              }
              else {
                paymentsLoadingState.setError(resp.message);
              }
        });
  }

  ///////////////////////Driver data//////////////////////////////////

  DriverData driverData = DriverData();

  //save driver data
  LoadingState saveDriverDataLoadingState = LoadingState();
  void saveDriverDataEndpoint(int submit, {VoidCallback? onSuccess}) {
    if (apiToken == null) return;
    saveDriverDataLoadingState = LoadingState();
    callEndpoint(_apiService.saveDriverData(apiToken!, driverData, submit),
        saveDriverDataLoadingState, notifyListeners, (resp) async {
      saveDriverDataLoadingState.setError(null);
      if (currentUser != null && submit == 1) {
        currentUser!.statusID = 4;
      }
      await getDriverDataFromServer();
      if (onSuccess != null) {
        onSuccess();
      }
    });
  }

  /////////////////////////////FAQ, Terms and conditions///////////////////////////////
  String? terms;
  LoadingState termsLoadingState = LoadingState();

  void getTermsEndpoint() { // Terms URL

    callEndpoint(_apiService.getTerms(), termsLoadingState, notifyListeners,
            (resp) {
          terms = resp;
          termsLoadingState.setError(null);
        });
  }

  /////////////////////// Settings //////////////////////////////////
  Setting? settings;

  void clearAllUserData() {
    notificationsList.clear();
    unseenNotificationsCount = 0;
  }

  /////////////////////////////UserPublicProfile///////////////////////////////
  ///////////////////////////////////////////////////////////////

  void saveEditDriverDocument(DriverDocument driverDocument, int? documentIndex) {
    driverData.documents ??= [];
    if (documentIndex != null && documentIndex >= 0 && documentIndex < driverData.documents!.length) {
      driverData.documents![documentIndex] = driverDocument;
    } else {
      int existingIndex = -1;
      if (driverDocument.documentName != null) {
        existingIndex = driverData.documents!.indexWhere((d) {
          if (d is DriverDocument) {
            return d.documentName?.trim() == driverDocument.documentName?.trim();
          }
          return false;
        });
      }
      if (existingIndex >= 0) {
        driverData.documents![existingIndex] = driverDocument;
      } else {
        driverData.documents!.add(driverDocument);
      }
    }
    notifyListeners();
  }

  // delete driver document
  void deleteDriverDocument(int? documentIndex) {
    if (documentIndex == null) return;
    if (documentIndex >= 0 && documentIndex < (driverData.documents?.length ?? 0)) {
      driverData.documents?.removeAt(documentIndex);
      notifyListeners();
    }
  }

  ///////////////////////////// FAQ /////////////////////////////////////////
  List<FaqItem> faqList = [];
  LoadingState faqLoadingState = LoadingState();

  Future<String> getApiLanguage() async {
    SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getString('languageCode') ?? 'ar';
  }

  Future<void> getFaqEndpoint() async {
    if (apiToken == null) {
      faqList = [];
      notifyListeners();
      return;
    }
    String lang = await getApiLanguage();
    faqLoadingState.setError(null);
    faqLoadingState.error = null;
    faqLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    try {
      final list = await _apiService.getFaqs(apiToken!, lang);
      faqList = list.map((e) => FaqItem.fromJson(e as Map<String, dynamic>)).toList();
      faqList.sort((a, b) => (a.sortOrder ?? 0).compareTo(b.sortOrder ?? 0));
      faqLoadingState.setError(null);
    } catch (e) {
      faqList = [];
      faqLoadingState.setError(1);
      faqLoadingState.error = "تعذر تحميل الأسئلة الشائعة، حاول مرة أخرى";
      if (kDebugMode) {
        logDebug("Error fetching faqs: $e");
      }
    } finally {
      faqLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
      notifyListeners();
    }
  }

  ///////////////////////////// Towing & Repair Services /////////////////////
  List<DriverServiceItem> towingServices = [];
  List<DriverServiceItem> repairCenters = [];
  LoadingState towingServicesLoadingState = LoadingState();
  LoadingState repairCentersLoadingState = LoadingState();

  Future<void> getTowingServicesEndpoint() async {
    if (apiToken == null) {
      towingServices = [];
      notifyListeners();
      return;
    }
    String lang = await getApiLanguage();
    towingServicesLoadingState.setError(null);
    towingServicesLoadingState.error = null;
    towingServicesLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    try {
      final list = await _apiService.getDriverServices(apiToken!, 'towing', lang);
      towingServices = list.map((e) => DriverServiceItem.fromJson(e as Map<String, dynamic>)).toList();
      towingServicesLoadingState.setError(null);
    } catch (e) {
      towingServices = [];
      towingServicesLoadingState.setError(1);
      towingServicesLoadingState.error = "تعذر تحميل الخدمات، حاول مرة أخرى";
      if (kDebugMode) {
        logDebug("Error fetching towing services: $e");
      }
    } finally {
      towingServicesLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
      notifyListeners();
    }
  }

  Future<void> getRepairCentersEndpoint() async {
    if (apiToken == null) {
      repairCenters = [];
      notifyListeners();
      return;
    }
    String lang = await getApiLanguage();
    repairCentersLoadingState.setError(null);
    repairCentersLoadingState.error = null;
    repairCentersLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    try {
      final list = await _apiService.getDriverServices(apiToken!, 'repair_center', lang);
      repairCenters = list.map((e) => DriverServiceItem.fromJson(e as Map<String, dynamic>)).toList();
      repairCentersLoadingState.setError(null);
    } catch (e) {
      repairCenters = [];
      repairCentersLoadingState.setError(1);
      repairCentersLoadingState.error = "تعذر تحميل الخدمات، حاول مرة أخرى";
      if (kDebugMode) {
        logDebug("Error fetching repair centers: $e");
      }
    } finally {
      repairCentersLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
      notifyListeners();
    }
  }

  ///////////////////////////// Complaint Suggestions ////////////////////////
  List<DriverComplaintSuggestionItem> complaintSuggestions = [];
  LoadingState complaintSuggestionsLoadingState = LoadingState();

  Future<void> getComplaintSuggestionsEndpoint() async {
    if (apiToken == null) {
      complaintSuggestions = [];
      notifyListeners();
      return;
    }
    String lang = await getApiLanguage();
    complaintSuggestionsLoadingState.setError(null);
    complaintSuggestionsLoadingState.error = null;
    complaintSuggestionsLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    try {
      final list = await _apiService.getComplaintSuggestions(apiToken!, lang);
      complaintSuggestions = list.map((e) => DriverComplaintSuggestionItem.fromJson(e as Map<String, dynamic>)).toList();
      complaintSuggestions.sort((a, b) => (a.sortOrder ?? 0).compareTo(b.sortOrder ?? 0));
      complaintSuggestionsLoadingState.setError(null);
    } catch (e) {
      complaintSuggestions = [];
      complaintSuggestionsLoadingState.setError(1);
      complaintSuggestionsLoadingState.error = "تعذر تحميل المقترحات، حاول مرة أخرى";
      if (kDebugMode) {
        logDebug("Error fetching complaint suggestions: $e");
      }
    } finally {
      complaintSuggestionsLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
      notifyListeners();
    }
  }

  ///////////////////////////// Support Tickets (Complaints & Reports) ////////
  List<DriverSupportTicketItem> mySupportTickets = [];
  LoadingState mySupportTicketsLoadingState = LoadingState();
  LoadingState submitTicketLoadingState = LoadingState();
  LoadingState supportTicketDetailsLoadingState = LoadingState();

  Future<void> getMySupportTicketsEndpoint() async {
    if (apiToken == null) {
      mySupportTickets = [];
      notifyListeners();
      return;
    }
    String lang = await getApiLanguage();
    mySupportTicketsLoadingState.setError(null);
    mySupportTicketsLoadingState.error = null;
    mySupportTicketsLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    try {
      final list = await _apiService.getMySupportTickets(apiToken!, lang);
      mySupportTickets = list.map((e) => DriverSupportTicketItem.fromJson(e as Map<String, dynamic>)).toList();
      mySupportTicketsLoadingState.setError(null);
    } catch (e) {
      mySupportTickets = [];
      mySupportTicketsLoadingState.setError(1);
      mySupportTicketsLoadingState.error = "تعذر تحميل الطلبات، حاول مرة أخرى";
      if (kDebugMode) {
        logDebug("Error fetching support tickets: $e");
      }
    } finally {
      mySupportTicketsLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
      notifyListeners();
    }
  }

  Future<bool> createSupportTicketEndpoint(
    Map<String, dynamic> body, {
    List<String>? attachmentPaths,
  }) async {
    if (apiToken == null) return false;
    submitTicketLoadingState.setError(null);
    submitTicketLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    try {
      await _apiService.createSupportTicket(apiToken!, body, attachmentPaths: attachmentPaths);
      submitTicketLoadingState.setError(null);
      return true;
    } catch (e) {
      submitTicketLoadingState.setError(1);
      if (kDebugMode) {
        logDebug("Error creating support ticket: $e");
      }
      return false;
    } finally {
      submitTicketLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
    }
  }

  Future<DriverSupportTicketItem?> getSupportTicketDetailsEndpoint(int id) async {
    if (apiToken == null) return null;
    String lang = await getApiLanguage();
    supportTicketDetailsLoadingState.setError(null);
    supportTicketDetailsLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    try {
      final res = await _apiService.getSupportTicketDetails(apiToken!, id, lang);
      supportTicketDetailsLoadingState.setError(null);
      return DriverSupportTicketItem.fromJson(res);
    } catch (e) {
      supportTicketDetailsLoadingState.setError(1);
      if (kDebugMode) {
        logDebug("Error fetching support ticket details: $e");
      }
      return null;
    } finally {
      supportTicketDetailsLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
    }
  }

  Future<bool> replyToSupportTicketEndpoint(
    int ticketId,
    String message, {
    String? imagePath,
    required Function(String errorMsg, bool isClosed) onError,
  }) async {
    if (apiToken == null) return false;
    submitTicketLoadingState.setError(null);
    submitTicketLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    try {
      await _apiService.replyToSupportTicket(
        apiToken!,
        ticketId,
        message,
        imagePath: imagePath,
      );
      submitTicketLoadingState.setError(null);
      return true;
    } catch (e) {
      submitTicketLoadingState.setError(1);
      if (e is ComplaintClosedException) {
        onError(e.message, true);
      } else {
        onError(ApiErrorMapper.toFriendlyMessage(e), false);
      }
      return false;
    } finally {
      submitTicketLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
    }
  }

  bool isAssignedBus() {
    return currentUser?.bus != null && currentUser!.bus!.isNotEmpty;
  }

  bool hasVehicleData() {
    if (isAssignedBus()) {
      return true;
    }
    final regLicense = currentUser?.registeredLicense ?? driverData.license ?? driverData.vehicleLicenseNumber;
    final regType = currentUser?.registeredVehicleType ?? driverData.vehicleType;
    return (regLicense != null && regLicense.trim().isNotEmpty) || (regType != null && regType.trim().isNotEmpty);
  }

  String getRegisteredVehicleType() {
    return currentUser?.registeredVehicleType ?? driverData.vehicleType ?? '';
  }

  String getRegisteredVehiclePlate() {
    return currentUser?.registeredLicense ?? driverData.license ?? driverData.vehicleLicenseNumber ?? '';
  }

  String getDriverVehicleDisplayName(BuildContext context) {
    if (currentUser?.bus == null || currentUser!.bus!.isEmpty) {
      return '';
    }

    final busMap = currentUser!.bus!;
    String? name;

    // Check eagerly loaded vehicle_type map or camelCase variant
    dynamic vtRaw = busMap['vehicle_type'] ?? busMap['vehicleType'];
    if (vtRaw != null && vtRaw is Map) {
      final vt = vtRaw;
      bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
      name = isArabic
          ? (vt['name_ar']?.toString() ?? vt['nameAr']?.toString())
          : (vt['name_en']?.toString() ?? vt['nameEn']?.toString());
      name ??= vt['name_ar']?.toString() ??
          vt['nameAr']?.toString() ??
          vt['name_en']?.toString() ??
          vt['nameEn']?.toString() ??
          vt['name']?.toString();
    } else if (vtRaw != null && vtRaw is! Map) {
      name = vtRaw.toString();
    }

    name ??= busMap['vehicle_type_name']?.toString() ??
        busMap['vehicleTypeName']?.toString() ??
        busMap['type']?.toString() ??
        busMap['car_type']?.toString() ??
        busMap['bus_type']?.toString() ??
        busMap['model']?.toString() ??
        busMap['name']?.toString() ??
        busMap['brand']?.toString() ??
        busMap['bus_number']?.toString() ??
        busMap['vehicle_number']?.toString();

    // Seats count / capacity
    dynamic seats = busMap['seats_count'] ??
        busMap['seatsCount'] ??
        busMap['seats'] ??
        busMap['capacity'];
    if (seats == null && vtRaw != null && vtRaw is Map) {
      seats = vtRaw['seats_count'] ?? vtRaw['seatsCount'] ?? vtRaw['seats'];
    }

    String seatsStr = '';
    if (seats != null && seats.toString().isNotEmpty) {
      seatsStr = " - $seats راكب";
    }

    if (name != null && name.trim().isNotEmpty) {
      return "${name.trim()}$seatsStr";
    }
    return '';
  }

  String getDriverVehiclePlate() {
    if (currentUser?.bus == null || currentUser!.bus!.isEmpty) {
      return '';
    }

    final busMap = currentUser!.bus!;
    final plate = busMap['license']?.toString() ??
        busMap['plate_number']?.toString() ??
        busMap['plateNumber']?.toString() ??
        busMap['plate']?.toString() ??
        busMap['license_plate']?.toString() ??
        busMap['licensePlate']?.toString() ??
        busMap['bus_number']?.toString() ??
        busMap['vehicle_number']?.toString() ??
        busMap['code']?.toString();

    if (plate != null && plate.trim().isNotEmpty) {
      return plate.trim();
    }
    return '';
  }

  // Emergency & Passenger Boarding Features
  LoadingState emergencyReasonsLoadingState = LoadingState();
  LoadingState sendEmergencyRequestLoadingState = LoadingState();
  List<EmergencyReason> emergencyReasons = [];

  Future<List<EmergencyReason>> getEmergencyReasonsEndpoint() async {
    if (apiToken == null) return [];
    emergencyReasonsLoadingState.setError(null);
    emergencyReasonsLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    try {
      final res = await _apiService.getEmergencyReasons(apiToken!);
      emergencyReasons = res;
      emergencyReasonsLoadingState.setError(null);
      return res;
    } catch (e) {
      emergencyReasonsLoadingState.setError(1);
      if (kDebugMode) {
        logDebug("Error fetching emergency reasons: $e");
      }
      return [];
    } finally {
      emergencyReasonsLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
    }
  }

  Future<Map<String, dynamic>?> sendEmergencyEndRequestEndpoint(
    int plannedTripId,
    String reason, {
    String? note,
  }) async {
    if (apiToken == null) throw Exception("unauthenticated");
    sendEmergencyRequestLoadingState.setError(null);
    sendEmergencyRequestLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);
    try {
      final res = await _apiService.sendEmergencyEndRequest(
        apiToken!,
        plannedTripId,
        reason,
        note: note,
      );
      sendEmergencyRequestLoadingState.setError(null);
      return res;
    } catch (e) {
      sendEmergencyRequestLoadingState.setError(1);
      if (kDebugMode) {
        logDebug("Error sending emergency end request: $e");
      }
      rethrow;
    } finally {
      sendEmergencyRequestLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
    }
  }

  // Document Replacement Feature
  LoadingState documentReplacementLoadingState = LoadingState();

  Future<Map<String, dynamic>> sendDocumentReplacementRequestEndpoint({
    required int documentId,
    String? documentNumber,
    String? expiryDate,
    required String documentImageLocalPath,
  }) async {
    if (apiToken == null) throw Exception("unauthenticated");

    documentReplacementLoadingState.setError(null);
    documentReplacementLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);

    try {
      File uploadImage = File(documentImageLocalPath);
      if (!uploadImage.existsSync()) {
        throw Exception("صورة المستند غير موجودة");
      }
      List<int> imageBytes = await uploadImage.readAsBytes();
      String imageBase64 = base64Encode(imageBytes);

      final res = await _apiService.sendDocumentReplacementRequest(
        apiToken!,
        documentId,
        documentNumber: documentNumber,
        expiryDate: expiryDate,
        documentImageBase64: imageBase64,
      );

      documentReplacementLoadingState.setError(null);

      // Refresh driver data immediately from server (no fake local update)
      await getDriverDataFromServer();

      return res;
    } catch (e) {
      documentReplacementLoadingState.setError(1);
      if (kDebugMode) {
        logDebug("Error sending document replacement request: $e");
      }
      rethrow;
    } finally {
      documentReplacementLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
      notifyListeners();
    }
  }

  DriverPerformance? driverPerformance;
  LoadingState driverPerformanceLoadingState = LoadingState();
  bool _isFetchingPerformance = false;

  Future<void> fetchDriverPerformance({bool force = false}) async {
    if (apiToken == null) return;
    if (_isFetchingPerformance && !force) return;

    _isFetchingPerformance = true;
    driverPerformanceLoadingState.setError(null);
    driverPerformanceLoadingState.error = null;
    driverPerformanceLoadingState.setLoadingStatus(ScreenState.LOADING, notifyListeners);

    try {
      final res = await _apiService.getDriverPerformanceSummary(apiToken!);
      if (res != null) {
        driverPerformance = res;
      }
      driverPerformanceLoadingState.setError(null);
      driverPerformanceLoadingState.error = null;
    } catch (e) {
      driverPerformanceLoadingState.setError(1);
      driverPerformanceLoadingState.error = ApiErrorMapper.toFriendlyMessage(e);
    } finally {
      _isFetchingPerformance = false;
      driverPerformanceLoadingState.setLoadingStatus(ScreenState.FINISH, notifyListeners);
      notifyListeners();
    }
  }
}

class _PendingLocationUpdate {
  final int tripId;
  final double lat;
  final double lng;
  final double speed;
  final DateTime capturedAt;

  const _PendingLocationUpdate({
    required this.tripId,
    required this.lat,
    required this.lng,
    required this.speed,
    required this.capturedAt,
  });
}
