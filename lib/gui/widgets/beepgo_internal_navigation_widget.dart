import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:google_navigation_flutter/google_navigation_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../../model/stop_skip_request.dart';
import '../../model/trip.dart';
import '../../model/trip_details.dart';
import '../../model/trip_lifecycle.dart';
import '../../utils/app_theme.dart';
import '../../utils/camera_follow_coordinator.dart';
import '../../utils/dp1_station_flow_coordinator.dart';
import '../../utils/dp2_trip_change_coordinator.dart';
import '../../utils/navigation_audio_controller.dart';
import '../../utils/map_auto_hide_prefs.dart';
import '../../utils/navigation_launcher_helper.dart';
import '../../utils/navigation_metrics_helper.dart';
import '../../utils/navigation_perf_metrics.dart';
import '../../utils/station_workflow_helper.dart';
import '../../utils/stop_progression_helper.dart';
import '../../utils/stop_skip_helper.dart';
import '../../utils/time_utils.dart';
import '../../utils/tools.dart';
import '../../view_models/this_application_view_model.dart';
import '../languages/l10n/app_localizations.dart';
import 'navigation_recovery_banner.dart';
import 'pending_skip_banner.dart';
import 'skip_stop_bottom_sheet.dart';
import 'station_guard_dialog.dart';
import 'station_passengers_bottom_sheet.dart';

class BeepGoInternalNavigationWidget extends StatefulWidget {
  final Trip trip;
  final ThisApplicationViewModel viewModel;
  final VoidCallback onExitNavigation;
  final NavigationAudioController? audioController;

  const BeepGoInternalNavigationWidget({
    super.key,
    required this.trip,
    required this.viewModel,
    required this.onExitNavigation,
    this.audioController,
  });

  @override
  State<BeepGoInternalNavigationWidget> createState() => _BeepGoInternalNavigationWidgetState();
}

class _BeepGoInternalNavigationWidgetState
    extends State<BeepGoInternalNavigationWidget>
    with WidgetsBindingObserver {
  double get effectiveArrivalRadiusMeters {
    if (_currentLifecycle != null && _currentLifecycle!.arrivalRadiusMeters > 0) {
      return _currentLifecycle!.arrivalRadiusMeters;
    }
    final settingRadius = widget.viewModel.settings?.distanceToStopToMarkArrived;
    if (settingRadius != null && settingRadius > 0) {
      return settingRadius.toDouble();
    }
    return 200.0;
  }

  GoogleNavigationViewController? _navigationViewController;
  StreamSubscription<Position>? _positionStreamSub;
  StreamSubscription<NavInfoEvent>? _navInfoSub;
  Timer? _syncTimer;
  Timer? _waitingTimer;
  Timer? _countdownTimer;

  // Map panels hide after a few seconds without a touch while driving (setting in More),
  // so the map, Google's turn arrows and the big sound / recenter buttons stay clear.
  bool _panelsVisible = true;
  bool _panelsMustShow = false;
  bool _showTapHint = false;
  Timer? _panelsHideTimer;
  Widget? _cachedMapView;
  Timer? _tapHintTimer;
  final ValueNotifier<int> _bottomCardTick = ValueNotifier<int>(0);
  bool _wasTargetEarly = false;

  gmaps.LatLng? _currentPosition;

  double? _sdkDistanceToNextStopMeters;
  double? _sdkRemainingDurationSeconds;
  String? _lastRenderedDistanceStr;
  String? _lastRenderedEtaStr;
  bool? _lastRenderedWithinRadius;
  bool _lastHadPosition = false;

  bool _isGuidanceActive = false;
  bool _isConfirmingArrival = false;
  bool _isDepartingStop = false;
  bool _isWithdrawingSkip = false;
  int _lastSeenSkipPushRevision = 0;
  int _lastSeenTripChangePushRevision = 0;

  late Trip _activeTripSnapshot;
  TripLifecycle? _currentLifecycle;
  ResolvedTargetStop? _currentTargetStop;
  int _waitingSecondsLeft = 0;

  late final StopProgressionTracker _stopTracker;
  late final Dp1StationFlowCoordinator _flowCoordinator;
  late final Dp2TripCancellationExitCoordinator _cancellationExitCoordinator;
  late final CameraFollowCoordinator _cameraFollowCoordinator;
  late final NavigationAudioController _audioController;
  String? _activeNavDestinationKey;
  bool _isNavSessionInitialized = false;
  bool _isInitializingNavSession = false;
  bool _isSettingDestination = false;
  bool _isLifecycleSyncInFlight = false;
  bool _isRetryingNavigation = false;
  bool _hasNavigationError = false;
  String? _navigationErrorMessage;
  bool _hasHandledTripEnd = false;
  bool _stationSheetExpanded = false;
  String? _lastFetchedManifestStopKey;

  void _seedTrackerFromViewModel(Trip trip) {
    final tripId = trip.id;
    if (tripId == null) return;
    _stopTracker.completedStopIds.addAll(widget.viewModel.getCompletedStopIdsForTrip(tripId));
    _stopTracker.completedDetailIds.addAll(widget.viewModel.getCompletedDetailIdsForTrip(tripId));
    _stopTracker.departedDetailIds.addAll(widget.viewModel.getDepartedDetailIdsForTrip(tripId));
    final vmFloor = widget.viewModel.getMonotonicStopIndexFloor(tripId);
    if (vmFloor > _stopTracker.highestDetailIndex) {
      _stopTracker.highestDetailIndex = vmFloor;
    }
  }

  void _onViewModelChanged() {
    if (!mounted || _cancellationExitCoordinator.hasHandled) return;
    final tripId = widget.trip.id;

    // DP-2 §6.2: Check termination signalled by 403/404 fetch, TRIP_CANCELLED location upload, or matching push
    final termInfo = widget.viewModel.getTerminatedInfoForTrip(tripId);
    if (termInfo != null) {
      _handleTripCancelledFromBackend(
        cause: termInfo['cause'],
        reasonText: termInfo['reason_text'],
      );
      return;
    }

    final tripRev = widget.viewModel.tripChangePushRevision;
    if (tripRev != _lastSeenTripChangePushRevision) {
      _lastSeenTripChangePushRevision = tripRev;
      final pushTripId = widget.viewModel.lastTripChangePushTripId;
      final pushType = widget.viewModel.lastTripChangePushType;
      if (pushTripId != null && pushTripId == tripId) {
        if (Dp2TripCancellationExitCoordinator.isTerminatingPush(pushType)) {
          _handleTripCancelledFromBackend(cause: pushType);
          return;
        } else {
          _performLifecycleSync(forceFresh: true);
        }
      }
    }

    final rev = widget.viewModel.skipDecisionPushRevision;
    if (rev != _lastSeenSkipPushRevision) {
      _lastSeenSkipPushRevision = rev;
      _performLifecycleSync(forceFresh: true);
    }
  }

  /// DP-2 §6.2: Single-shot safe exit handler when active trip is cancelled or unassigned.
  /// NEVER calls `endTripRedesign` or any financial settlement path.
  Future<void> _handleTripCancelledFromBackend({
    String? cause,
    String? reasonText,
  }) async {
    await _cancellationExitCoordinator.handleOnce(
      cause: cause,
      reasonText: reasonText,
      stopGuidance: () async {
        if (_isGuidanceActive) {
          _isGuidanceActive = false;
          await GoogleMapsNavigator.stopGuidance();
        }
      },
      stopBackgroundTracking: () async {
        await widget.viewModel.stopBackgroundTracking();
      },
      clearManifest: () {
        widget.viewModel.clearManifest();
        widget.viewModel.clearTerminatedInfoForTrip(widget.trip.id);
      },
      cancelTimersAndPendingSkip: () {
        _syncTimer?.cancel();
        _waitingTimer?.cancel();
        _countdownTimer?.cancel();
        _positionStreamSub?.cancel();
        _navInfoSub?.cancel();
        if (mounted) {
          setState(() {
            _currentLifecycle = null;
          });
        }
      },
      showBlockingDialog: (String dialogMessage) async {
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text(
              'تم إلغاء الرحلة',
              style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
            ),
            content: Text(
              dialogMessage,
              style: const TextStyle(fontFamily: 'Cairo'),
            ),
            actions: [
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text(
                  'حسناً',
                  style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        );
      },
      exitNavigation: () {
        widget.viewModel.getDriverTripsEndpoint();
        if (mounted) {
          widget.onExitNavigation();
        }
      },
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _stopTracker = StopProgressionTracker();
    _flowCoordinator = Dp1StationFlowCoordinator();
    _cancellationExitCoordinator = Dp2TripCancellationExitCoordinator();
    _lastSeenSkipPushRevision = widget.viewModel.skipDecisionPushRevision;
    _lastSeenTripChangePushRevision = widget.viewModel.tripChangePushRevision;
    widget.viewModel.addListener(_onViewModelChanged);
    _audioController =
        widget.audioController ?? NavigationAudioController.instance;
    _audioController.load().then((_) {
      if (mounted && _isNavSessionInitialized) {
        _audioController.applyToNavigationSession(
          isNavSessionInitialized: true,
        );
      }
    });
    _cameraFollowCoordinator = CameraFollowCoordinator(
      onRestoreFollow: _applyFollowCameraToView,
    );
    MapAutoHidePrefs.seconds.addListener(_showPanels);
    MapAutoHidePrefs.load().then((_) {
      if (mounted) _schedulePanelsHide();
    });
    _activeTripSnapshot = widget.trip;
    _currentLifecycle = widget.trip.lifecycle;
    _waitingSecondsLeft = _currentLifecycle?.waitingSecondsRemaining ?? 0;
    _seedTrackerFromViewModel(widget.trip);
    _currentTargetStop = _stopTracker.recordAndResolve(
      trip: _activeTripSnapshot,
      lifecycleOverride: _currentLifecycle,
    );
    final initialPhase = _currentLifecycle?.tripPhase ??
        StopProgressionHelper.effectivePhase(_activeTripSnapshot);
    if (initialPhase == 'at_stop_waiting' ||
        initialPhase == 'arrived_at_final_stop') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _ensureStopManifestLoaded(initialPhase, _currentTargetStop);
        }
      });
    }

    final sharedPos = widget.viewModel.latestTrackedPosition;
    if (sharedPos != null) {
      _currentPosition = gmaps.LatLng(sharedPos.latitude, sharedPos.longitude);
    }
    // DP-1 §5.8: Force one authoritative server lifecycle sync on init/reopen
    // so departed stops, pending skip banners, and unacknowledged skip decisions
    // are recovered cleanly without depending on push delivery.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _performLifecycleSync(forceFresh: true);
      }
    });
    _initializeNavigationFlow();
    _scheduleNextLifecycleSync();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final target = _currentTargetStop;
      final scheduledDt = Tools.safeParseTripDateTime(
        _activeTripSnapshot.plannedDate,
        target?.plannedTimestamp,
      );
      final bool isEarlyNow =
          scheduledDt != null && scheduledDt.isAfter(TimeUtils.egyptNow());
      if (isEarlyNow || _wasTargetEarly) {
        _wasTargetEarly = isEarlyNow;
        _bottomCardTick.value++;
      }
    });
  }

  @override
  void didUpdateWidget(covariant BeepGoInternalNavigationWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trip.id != oldWidget.trip.id) {
      _stopTracker.reset();
      _flowCoordinator.reset();
      _activeNavDestinationKey = null;
      _hasHandledTripEnd = false;
      _activeTripSnapshot = widget.trip;
      _currentLifecycle = widget.trip.lifecycle;
      _waitingSecondsLeft = _currentLifecycle?.waitingSecondsRemaining ?? 0;
      _seedTrackerFromViewModel(widget.trip);
      _currentTargetStop = _stopTracker.recordAndResolve(
        trip: _activeTripSnapshot,
        lifecycleOverride: _currentLifecycle,
      );
      _syncNavigationForResolvedTarget(forceDestinationUpdate: true);
      return;
    }

    if (widget.trip != oldWidget.trip) {
      _seedTrackerFromViewModel(widget.trip);
      if (_stopTracker.shouldAcceptUpdate(trip: widget.trip)) {
        _activeTripSnapshot = widget.trip;
        if (widget.trip.lifecycle != null) {
          _currentLifecycle = widget.trip.lifecycle;
          _waitingSecondsLeft = widget.trip.lifecycle!.waitingSecondsRemaining;
        }
      }
      _currentTargetStop = _stopTracker.recordAndResolve(
        trip: _activeTripSnapshot,
        lifecycleOverride: _currentLifecycle,
      );
      _syncNavigationForResolvedTarget();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _performLifecycleSync(forceFresh: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.viewModel.removeListener(_onViewModelChanged);
    _cameraFollowCoordinator.dispose();
    _syncTimer?.cancel();
    _waitingTimer?.cancel();
    _countdownTimer?.cancel();
    _panelsHideTimer?.cancel();
    _tapHintTimer?.cancel();
    MapAutoHidePrefs.seconds.removeListener(_showPanels);
    _bottomCardTick.dispose();
    _positionStreamSub?.cancel();
    _navInfoSub?.cancel();
    _audioController.markSessionInactive();
    if (_isGuidanceActive) {
      try {
        GoogleMapsNavigator.stopGuidance();
      } catch (_) {}
    }
    _navigationViewController = null;
    super.dispose();
  }

  gmaps.LatLng _initialCameraFallbackLatLng() {
    final stops = _activeTripSnapshot.plannedTripDetail;
    if (stops != null) {
      for (final detail in stops) {
        if (detail is TripDetails && detail.stop != null) {
          final lat = double.tryParse(detail.stop!.lat ?? '');
          final lng = double.tryParse(detail.stop!.lng ?? '');
          if (lat != null && lng != null) {
            return gmaps.LatLng(lat, lng);
          }
        }
      }
    }
    return const gmaps.LatLng(30.0444, 31.2357);
  }

  Future<void> _initializeNavigationFlow() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled || !mounted) return;

    final LocationPermission permission = await Geolocator.checkPermission();
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      if (mounted) {
        setState(() {
          _hasNavigationError = true;
          _navigationErrorMessage =
              'إذن الموقع مطلوب لتشغيل الملاحة. يمكنك متابعة الرحلة أو فتح خرائط Google.';
        });
      }
      return;
    }

    // Sequential: (1) Terms -> (2) initializeNavigationSession -> (3) startGuidance -> (4) live tracking
    await _initGoogleNavigationSession();
    if (!mounted) return;
    await _startLiveNavigationTracking();
  }

  Future<void> _initGoogleNavigationSession() async {
    if (_isInitializingNavSession) return;
    _isInitializingNavSession = true;

    try {
      bool termsAccepted = await GoogleMapsNavigator.areTermsAccepted();
      if (!termsAccepted) {
        termsAccepted = await GoogleMapsNavigator.showTermsAndConditionsDialog(
          'تطبيقات بيجبجو للكباتن',
          'BeepGo Driver',
        );
      }

      if (!termsAccepted) {
        if (mounted) {
          setState(() {
            _isNavSessionInitialized = false;
            _isGuidanceActive = false;
            _hasNavigationError = true;
            _navigationErrorMessage = 'يجب قبول شروط خدمة الملاحة لتشغيل التوجيه';
          });
        }
        return;
      }

      await GoogleMapsNavigator.initializeNavigationSession();
      _isNavSessionInitialized = true;
      await _audioController.applyToNavigationSession(
        isNavSessionInitialized: true,
      );
      _listenToNavInfo();
      if (mounted) {
        setState(() {
          _hasNavigationError = false;
          _navigationErrorMessage = null;
        });
      }
      await _syncNavigationForResolvedTarget(forceDestinationUpdate: true);
    } catch (e) {
      debugPrint("[GoogleNavSDK] Session initialization failure: $e");
      if (mounted) {
        setState(() {
          _isNavSessionInitialized = false;
          _isGuidanceActive = false;
          _hasNavigationError = true;
          _navigationErrorMessage =
              'تعذر تشغيل التوجيه الصوتي. يمكنك متابعة المسار بدون توجيه أو فتح خرائط Google.';
        });
      }
    } finally {
      _isInitializingNavSession = false;
    }
  }

  void _listenToNavInfo() {
    try {
      // one listener for the whole trip: a retried session setup must not add a second one
      _navInfoSub?.cancel();
      _navInfoSub = GoogleMapsNavigator.setNavInfoListener((NavInfoEvent event) {
        if (!mounted) return;
        final navDist = event.navInfo.distanceToNextDestinationMeters;
        final navTime = event.navInfo.timeToNextDestinationSeconds;
        final double? newDist = (navDist != null && navDist >= 0) ? navDist.toDouble() : null;
        final double? newTime = (navTime != null && navTime >= 0) ? navTime.toDouble() : null;

        _sdkDistanceToNextStopMeters = newDist;
        _sdkRemainingDurationSeconds = newTime;

        final newEtaStr = NavigationMetricsHelper.formatEtaDisplay(
          NavigationMetricsHelper.computeDrivingEtaMinutes(
            sdkRemainingDurationSeconds: newTime,
          ),
        );

        bool displayChanged = newEtaStr != _lastRenderedEtaStr;
        if (!displayChanged && _currentPosition == null) {
          final fallbackDistStr = NavigationMetricsHelper.formatDistanceDisplay(
            gpsDistanceMeters: null,
            sdkDistanceMeters: newDist,
            hasPosition: false,
          );
          if (fallbackDistStr != _lastRenderedDistanceStr) {
            displayChanged = true;
          }
        }

        if (displayChanged) {
          setState(() {});
        }
      });
    } catch (e) {
      debugPrint("[GoogleNavSDK] NavInfo listener note: $e");
    }
  }

  ResolvedTargetStop? _resolveCurrentTargetStop() {
    return StopProgressionHelper.resolveAuthoritativeTargetStop(
      _activeTripSnapshot,
      lifecycleOverride: _currentLifecycle,
      completedStopIds: _stopTracker.completedStopIds,
      completedDetailIds: _stopTracker.completedDetailIds,
      minAllowedDetailIndex: _stopTracker.highestDetailIndex,
    );
  }

  Future<void> _syncNavigationForResolvedTarget({
    bool forceDestinationUpdate = false,
  }) async {
    final resolved = _stopTracker.recordAndResolve(
      trip: _activeTripSnapshot,
      lifecycleOverride: _currentLifecycle,
    );
    _currentTargetStop = resolved;

    final phase = StopProgressionHelper.effectivePhase(
      _activeTripSnapshot,
      lifecycleOverride: _currentLifecycle,
    );
    if (phase == StopSkipHelper.phaseFinalStopSkippedReview) {
      if (_isGuidanceActive) {
        try {
          await GoogleMapsNavigator.stopGuidance();
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _isGuidanceActive = false;
          _activeNavDestinationKey = null;
          _hasNavigationError = false;
          _navigationErrorMessage = null;
        });
      }
      // Strict D-02 rule: NEVER auto-end or trigger financial settlement on final-stop skip.
      return;
    }
    if (phase == 'completed') {
      if (_isGuidanceActive) {
        try {
          await GoogleMapsNavigator.stopGuidance();
        } catch (_) {}
        if (mounted) {
          setState(() {
            _isGuidanceActive = false;
            _activeNavDestinationKey = null;
          });
        }
      }
      _handleTripEndFromBackend();
      return;
    }

    if (resolved == null || !resolved.hasValidCoordinates) {
      if (_isGuidanceActive) {
        try {
          await GoogleMapsNavigator.stopGuidance();
        } catch (_) {}
      }
      if (mounted) {
        setState(() {
          _isGuidanceActive = false;
          _activeNavDestinationKey = null;
          if (_isNavSessionInitialized) {
            _hasNavigationError = true;
            _navigationErrorMessage = 'لا تتوفر إحداثيات صالحة للمحطة الحالية';
          }
        });
      }
      return;
    }

    if (!forceDestinationUpdate &&
        _activeNavDestinationKey == resolved.targetIdentityKey &&
        _isGuidanceActive &&
        !_hasNavigationError) {
      return;
    }

    if (!_isNavSessionInitialized || _isInitializingNavSession || _isSettingDestination) {
      return;
    }

    await _setTripDestinationsForTarget(resolved);
  }

  Future<void> _setTripDestinationsForTarget(ResolvedTargetStop target) async {
    if (!target.hasValidCoordinates) return;

    _isSettingDestination = true;
    final requestedKey = target.targetIdentityKey;

    try {
      final destinations = Destinations(
        waypoints: [
          NavigationWaypoint.withLatLngTarget(
            title: target.name,
            target: LatLng(latitude: target.lat!, longitude: target.lng!),
          ),
        ],
        displayOptions: NavigationDisplayOptions(
          showDestinationMarkers: true,
        ),
      );

      NavigationPerfCounters.instance.recordNavDestinationUpdate();
      final status = await GoogleMapsNavigator.setDestinations(destinations);
      if (!mounted) return;

      // If authoritative target advanced while waiting, re-sync immediately.
      if (_currentTargetStop?.targetIdentityKey != requestedKey) {
        _isSettingDestination = false;
        await _syncNavigationForResolvedTarget(forceDestinationUpdate: true);
        return;
      }

      if (status == NavigationRouteStatus.statusOk) {
        await GoogleMapsNavigator.startGuidance();
        if (!mounted) return;
        setState(() {
          _activeNavDestinationKey = requestedKey;
          _isGuidanceActive = true;
          _hasNavigationError = false;
          _navigationErrorMessage = null;
        });
        if (!_cameraFollowCoordinator.isPausedByUser) {
          _cameraFollowCoordinator.recenterNow();
        }
      } else {
        debugPrint("[GoogleNavSDK] setDestinations non-ok status: $status");
        setState(() {
          _isGuidanceActive = false;
          _hasNavigationError = true;
          _navigationErrorMessage = 'تعذر تحديد المسار للمحطة الحالية';
        });
      }
    } catch (e) {
      debugPrint("[GoogleNavSDK] setDestinations failure: $e");
      if (mounted) {
        setState(() {
          _isGuidanceActive = false;
          _hasNavigationError = true;
          _navigationErrorMessage =
              'تعذر بدء التوجيه للمحطة الحالية. يمكنك متابعة المسار أو فتح خرائط Google.';
        });
      }
    } finally {
      _isSettingDestination = false;
    }
  }

  Future<void> _retryNavigationSetup() async {
    if (_isRetryingNavigation) return;
    setState(() {
      _isRetryingNavigation = true;
      _hasNavigationError = false;
      _navigationErrorMessage = null;
    });
    try {
      if (!_isNavSessionInitialized) {
        await _initGoogleNavigationSession();
      } else {
        await _syncNavigationForResolvedTarget(forceDestinationUpdate: true);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isRetryingNavigation = false;
        });
      }
    }
  }

  Future<void> _openExternalGoogleMaps() async {
    final target = _resolveCurrentTargetStop() ?? _currentTargetStop;
    final launched = await NavigationLauncherHelper.launchForTargetStop(target);
    if (!launched && mounted) {
      Fluttertoast.showToast(
        msg: 'تعذر فتح خرائط Google للمحطة الحالية',
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }

  Future<void> _startLiveNavigationTracking() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled || !mounted) return;

    final LocationPermission permission = await Geolocator.checkPermission();
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      return;
    }

    if (_currentPosition == null) {
      final sharedPos = widget.viewModel.latestTrackedPosition;
      if (sharedPos != null && mounted) {
        _handleGpsUpdate(sharedPos);
      } else {
        try {
          final lastKnown = await Geolocator.getLastKnownPosition();
          if (lastKnown != null && mounted) {
            _handleGpsUpdate(lastKnown);
          }
        } catch (_) {}
      }
    }

    // Reuse the single Geolocator foreground stream managed by ThisApplicationViewModel
    // instead of starting a second competing getPositionStream().
    await _positionStreamSub?.cancel();
    if (!mounted) return;
    _positionStreamSub = widget.viewModel.trackedPositionStream.listen(
      _handleGpsUpdate,
      onError: (_) {},
    );
  }

  /// Only reads the shared position. Never call recordObservedPosition from here: this method
  /// listens to the stream that call feeds, so it would loop forever and freeze the app.
  void _handleGpsUpdate(Position pos) {
    final latLng = gmaps.LatLng(pos.latitude, pos.longitude);
    _currentPosition = latLng;

    final resolved = _resolveCurrentTargetStop() ?? _currentTargetStop;
    final double? distMeters = _getRealGpsDistanceToTargetStop(resolved);
    final String nextDistStr = NavigationMetricsHelper.formatDistanceDisplay(
      gpsDistanceMeters: distMeters,
      sdkDistanceMeters: _sdkDistanceToNextStopMeters,
      hasPosition: true,
    );
    final bool nextWithinRadius = resolved != null &&
        resolved.hasValidCoordinates &&
        NavigationMetricsHelper.isWithinArrivalRadius(
          gpsDistanceMeters: distMeters,
          radiusMeters: effectiveArrivalRadiusMeters,
        );

    final bool shouldRebuild = !_lastHadPosition ||
        nextDistStr != _lastRenderedDistanceStr ||
        nextWithinRadius != _lastRenderedWithinRadius;

    if (shouldRebuild && mounted) {
      setState(() {});
    }
  }

  void _scheduleNextLifecycleSync() {
    _syncTimer?.cancel();
    if (!mounted) return;
    final phase = _currentLifecycle?.tripPhase ??
        StopProgressionHelper.effectivePhase(_activeTripSnapshot);
    final interval = NavigationRefreshPolicy.syncIntervalForPhase(phase);
    _syncTimer = Timer(interval, () async {
      if (!mounted) return;
      await _performLifecycleSync();
      if (mounted) {
        _scheduleNextLifecycleSync();
      }
    });
  }

  Future<void> _performLifecycleSync({bool forceFresh = false}) async {
    if (_isLifecycleSyncInFlight || _cancellationExitCoordinator.hasHandled) return;
    final tripId = widget.trip.id;
    if (tripId == null) return;

    _isLifecycleSyncInFlight = true;
    try {
      final freshTrip = await widget.viewModel.fetchPlannedTripDetailsQuietly(
        tripId,
        forceFresh: forceFresh,
      );
      if (!mounted) return;
      final termInfo = widget.viewModel.getTerminatedInfoForTrip(tripId);
      if (termInfo != null) {
        await _handleTripCancelledFromBackend(
          cause: termInfo['cause'],
          reasonText: termInfo['reason_text'],
        );
        return;
      }
      if (freshTrip == null) return;

      final syncLifecycle = freshTrip.lifecycle;
      if (syncLifecycle?.tripPhase == 'cancelled') {
        await _handleTripCancelledFromBackend(
          cause: syncLifecycle?.cancellationCause,
          reasonText: syncLifecycle?.cancellationReason,
        );
        return;
      }

      if (!_stopTracker.shouldAcceptUpdate(trip: freshTrip)) {
        return;
      }

      final previousSnapshot = _activeTripSnapshot;
      final newLifecycle = freshTrip.lifecycle ?? _currentLifecycle;
      final resolvedTarget = _stopTracker.recordAndResolve(
        trip: freshTrip,
        lifecycleOverride: newLifecycle,
      );

      final bool meaningfulChange =
          TripSnapshotComparator.hasMeaningfulChange(previousSnapshot, freshTrip) ||
              resolvedTarget?.targetIdentityKey != _currentTargetStop?.targetIdentityKey;

      _activeTripSnapshot = freshTrip;
      _currentLifecycle = newLifecycle;
      _currentTargetStop = resolvedTarget;
      final nextWaitSeconds =
          newLifecycle?.waitWindowSecondsRemaining ??
              newLifecycle?.waitingSecondsRemaining ??
              _waitingSecondsLeft;
      final newPhase = newLifecycle?.tripPhase ??
          StopProgressionHelper.effectivePhase(freshTrip);

      if (newPhase != 'at_stop_waiting' && newPhase != 'arrived_at_final_stop') {
        _lastFetchedManifestStopKey = null;
        if (_stationSheetExpanded && mounted) {
          _stationSheetExpanded = false;
        }
      }

      if ((meaningfulChange || !mounted) && mounted) {
        setState(() {
          _waitingSecondsLeft = nextWaitSeconds;
        });
      } else {
        _waitingSecondsLeft = nextWaitSeconds;
      }

      if (newPhase == 'at_stop_waiting' || newPhase == 'arrived_at_final_stop') {
        if (newPhase == 'at_stop_waiting') {
          _startWaitingCountdownIfNeeded();
        }
        _ensureStopManifestLoaded(newPhase, resolvedTarget);
      }

      await _syncNavigationForResolvedTarget();

      // DP-1 C6: Recover any unacknowledged skip decision from sync without relying on push.
      if (mounted) {
        await _flowCoordinator.processRecoveredDecision(
          trip: freshTrip,
          lifecycleOverride: newLifecycle,
          sendAcknowledge: (reqId) async {
            await widget.viewModel.acknowledgeSkipRequestEndpoint(
              reqId,
              plannedTripId: tripId,
            );
          },
          onApproved: (decision) async {
            if (!mounted) return;
            Fluttertoast.showToast(
              msg: decision.isFinalStop
                  ? 'تمت الموافقة على تخطي المحطة الأخيرة — بانتظار مراجعة العمليات'
                  : 'تمت الموافقة على تخطي المحطة — جاري التوجيه للمحطة التالية',
              toastLength: Toast.LENGTH_LONG,
            );
            await _syncNavigationForResolvedTarget(forceDestinationUpdate: true);
          },
          onRejected: (decision) async {
            if (!mounted) return;
            await _showSkipRejectedDialog(decision);
          },
        );
      }
    } finally {
      _isLifecycleSyncInFlight = false;
    }
  }

  Future<void> _showSkipRejectedDialog(SkipRequestDecision decision) async {
    if (!mounted) return;
    final reason = (decision.reviewNote != null && decision.reviewNote!.trim().isNotEmpty)
        ? decision.reviewNote!.trim()
        : 'تم رفض طلب التخطي من قبل إدارة العمليات.';
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.cancel_outlined, color: Color(0xFFDC2626)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'تم رفض طلب تخطي المحطة',
                  style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (decision.stopName != null && decision.stopName!.isNotEmpty) ...[
                Text(
                  'المحطة: ${decision.stopName}',
                  style: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                'سبب الرفض: $reason',
                style: const TextStyle(fontFamily: 'Cairo', fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              const Text(
                'يرجى التوجه للمحطة أو إرسال طلب جديد بدليل مصور حديث عند استمرار التعذر.',
                style: TextStyle(fontFamily: 'Cairo', fontSize: 12, color: Color(0xFF475569)),
              ),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.beepgoDarkNavy,
                foregroundColor: Colors.white,
              ),
              child: const Text('فهمت', style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  void _ensureStopManifestLoaded(String phase, ResolvedTargetStop? target) {
    final tripId = widget.trip.id;
    if (tripId == null) return;
    final key = '$tripId:${target?.stopId ?? phase}';
    if (_lastFetchedManifestStopKey == key) return;
    _lastFetchedManifestStopKey = key;
    widget.viewModel.fetchPassengerManifest(tripId);
  }

  void _startWaitingCountdownIfNeeded() {
    _waitingTimer?.cancel();
    if (_waitingSecondsLeft <= 0) return;

    _waitingTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_waitingSecondsLeft > 0) {
        _waitingSecondsLeft--;
        _bottomCardTick.value++;
      } else {
        t.cancel();
        // After waiting countdown reaches 0, perform Backend Lifecycle Sync (no local auto-end)
        _performLifecycleSync();
      }
    });
  }

  /// End the trip on the server first; leave the trip screen only once it is really ended,
  /// otherwise the trip stays open on the server and operations see it as late.
  Future<void> _endTripFromButton() async {
    final ok = await widget.viewModel.endTripRedesign(widget.trip.id!);
    if (!mounted) return;
    if (ok) {
      widget.onExitNavigation();
      return;
    }
    Fluttertoast.showToast(
      msg: widget.viewModel.lastEndTripError ?? "تعذر إنهاء الرحلة. حاول مرة أخرى.",
      toastLength: Toast.LENGTH_LONG,
      backgroundColor: const Color(0xFFDC2626),
      textColor: Colors.white,
    );
  }

  void _handleTripEndFromBackend() async {
    if (_hasHandledTripEnd) return;
    _hasHandledTripEnd = true;
    Fluttertoast.showToast(msg: "اكتملت الرحلة بنجاح");
    await widget.viewModel.endTripRedesign(widget.trip.id!);
    if (mounted) {
      widget.onExitNavigation();
    }
  }

  double? _getRealGpsDistanceToTargetStop([ResolvedTargetStop? targetOverride]) {
    if (_currentPosition == null) return null;

    final target = targetOverride ?? _resolveCurrentTargetStop() ?? _currentTargetStop;
    if (target == null || !target.hasValidCoordinates) {
      return null;
    }

    return Geolocator.distanceBetween(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      target.lat!,
      target.lng!,
    );
  }

  Future<void> _handleConfirmArrival() async {
    if (_isConfirmingArrival || _flowCoordinator.isArrivalInFlight) return;
    if (_currentPosition == null) {
      Fluttertoast.showToast(msg: "جاري تحديد موقعك الـ GPS...");
      return;
    }

    final target = _resolveCurrentTargetStop() ?? _currentTargetStop;
    final int? targetDetailId = target?.detailId ?? _currentLifecycle?.currentDetailId;

    setState(() {
      _isConfirmingArrival = true;
    });

    final result = await _flowCoordinator.executeConfirmArrival(
      plannedTripId: widget.trip.id!,
      plannedTripDetailId: targetDetailId,
      lat: _currentPosition!.latitude,
      lng: _currentPosition!.longitude,
      sendConfirmArrival: ({
        required int plannedTripId,
        required int? plannedTripDetailId,
        required double lat,
        required double lng,
      }) =>
          widget.viewModel.confirmArrivalEndpoint(
        plannedTripId,
        lat,
        lng,
        plannedTripDetailId: plannedTripDetailId,
      ),
      onResync: () => _performLifecycleSync(forceFresh: true),
    );

    if (!mounted) return;
    setState(() {
      _isConfirmingArrival = false;
    });

    final res = result.response;
    switch (result.outcome) {
      case ConfirmArrivalOutcome.ignoredInFlight:
        return;
      case ConfirmArrivalOutcome.arrived:
      case ConfirmArrivalOutcome.alreadyArrived:
        Fluttertoast.showToast(msg: res['message']?.toString() ?? "تم تأكيد الوصول بنجاح");
        await _performLifecycleSync(forceFresh: true);
        if (mounted && widget.trip.id != null) {
          _lastFetchedManifestStopKey = null;
          await widget.viewModel.fetchPassengerManifest(widget.trip.id!, force: true);
        }
        return;
      case ConfirmArrivalOutcome.requiresDeparture:
        if (widget.trip.id != null) {
          widget.viewModel.fetchPassengerManifest(widget.trip.id!, force: true);
        }
        setState(() {
          _stationSheetExpanded = true;
        });
        Fluttertoast.showToast(
          msg: res['message']?.toString() ?? 'يرجى تأكيد مغادرة المحطة السابقة أولاً',
          toastLength: Toast.LENGTH_LONG,
          backgroundColor: const Color(0xFFD97706),
          textColor: Colors.white,
        );
        return;
      case ConfirmArrivalOutcome.requiresResync:
        Fluttertoast.showToast(
          msg: res['message']?.toString() ?? 'تم تحديث المحطة الحالية من الخادم',
          toastLength: Toast.LENGTH_LONG,
          backgroundColor: const Color(0xFFD97706),
          textColor: Colors.white,
        );
        return;
      case ConfirmArrivalOutcome.blocked:
        final blocker = StationBlockerSummary.fromResponse(res);
        if (widget.trip.id != null) {
          widget.viewModel.fetchPassengerManifest(widget.trip.id!, force: true);
        }
        final int count = blocker.primaryCode == StationBlockerSummary.codeAlightingPending
            ? blocker.alightingPendingCount
            : (blocker.primaryCode == StationBlockerSummary.codePassengersPending
                ? blocker.pendingCount
                : blocker.uncollectedCashCount);

        StationGuardDialog.show(
          context,
          code: blocker.primaryCode,
          message: blocker.headlineMessage,
          count: count > 0 ? count : null,
          blockerSummary: blocker,
          onViewAction: () {
            if (mounted) {
              setState(() {
                _stationSheetExpanded = true;
              });
            }
          },
        );
        return;
      case ConfirmArrivalOutcome.failed:
        final rawMsg = res['message']?.toString().trim() ?? '';
        String errorMsg = rawMsg.isNotEmpty ? rawMsg : "تعذر تأكيد الوصول";
        Fluttertoast.showToast(
          msg: errorMsg,
          toastLength: Toast.LENGTH_LONG,
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
        return;
    }
  }

  Future<void> _handleDepartStop() async {
    final tripId = widget.trip.id;
    if (tripId == null || _isDepartingStop || _flowCoordinator.isDepartInFlight) return;

    final isExplicit = _currentLifecycle?.isExplicitDeparture ?? false;
    if (!isExplicit) {
      await _performLifecycleSync(forceFresh: true);
      return;
    }

    final target = _resolveCurrentTargetStop() ?? _currentTargetStop;
    final int? detailId = _currentLifecycle?.currentDetailId ?? target?.detailId;
    if (detailId == null) {
      await _performLifecycleSync(forceFresh: true);
      return;
    }

    setState(() {
      _isDepartingStop = true;
    });

    final result = await _flowCoordinator.executeDepartStop(
      plannedTripId: tripId,
      plannedTripDetailId: detailId,
      stopId: target?.stopId,
      tracker: _stopTracker,
      sendDepartStop: ({
        required int plannedTripId,
        required int plannedTripDetailId,
        required String requestId,
      }) =>
          widget.viewModel.departStopEndpoint(
        plannedTripId: plannedTripId,
        plannedTripDetailId: plannedTripDetailId,
        requestId: requestId,
        stopId: target?.stopId,
      ),
      onResync: () => _performLifecycleSync(forceFresh: true),
    );

    if (!mounted) return;
    setState(() {
      _isDepartingStop = false;
    });

    final res = result.response;
    switch (result.outcome) {
      case DepartStopOutcome.ignoredInFlight:
        return;
      case DepartStopOutcome.departed:
        setState(() {
          _stationSheetExpanded = false;
          _lastFetchedManifestStopKey = null;
        });
        Fluttertoast.showToast(
          msg: res['message']?.toString() ?? 'تم تأكيد المغادرة بنجاح',
        );
        await _performLifecycleSync(forceFresh: true);
        await _syncNavigationForResolvedTarget(forceDestinationUpdate: true);
        return;
      case DepartStopOutcome.blocked:
        final blocker = StationBlockerSummary.fromResponse(res);
        final int count = blocker.primaryCode == StationBlockerSummary.codeAlightingPending
            ? blocker.alightingPendingCount
            : (blocker.primaryCode == StationBlockerSummary.codePassengersPending
                ? blocker.pendingCount
                : blocker.uncollectedCashCount);
        StationGuardDialog.show(
          context,
          code: blocker.primaryCode,
          message: blocker.headlineMessage,
          count: count > 0 ? count : null,
          blockerSummary: blocker,
          onViewAction: () {
            if (mounted) {
              setState(() {
                _stationSheetExpanded = true;
              });
            }
          },
        );
        return;
      case DepartStopOutcome.waitWindowActive:
      case DepartStopOutcome.failed:
        Fluttertoast.showToast(
          msg: res['message']?.toString() ?? 'تعذر تأكيد المغادرة. يرجى المحاولة مرة أخرى.',
          toastLength: Toast.LENGTH_LONG,
          backgroundColor: const Color(0xFFD97706),
          textColor: Colors.white,
        );
        return;
    }
  }

  Future<void> _handleWithdrawPendingSkip(int requestId) async {
    final tripId = widget.trip.id;
    if (tripId == null || _isWithdrawingSkip || _flowCoordinator.isWithdrawInFlight) return;
    setState(() {
      _isWithdrawingSkip = true;
    });
    final res = await _flowCoordinator.executeWithdrawSkip(
      requestId: requestId,
      sendWithdraw: (id) => widget.viewModel.withdrawSkipRequestEndpoint(
        id,
        plannedTripId: tripId,
      ),
      onResync: () => _performLifecycleSync(forceFresh: true),
    );
    if (!mounted) return;
    setState(() {
      _isWithdrawingSkip = false;
    });
    if (res != null) {
      Fluttertoast.showToast(
        msg: res['message']?.toString() ?? 'تم سحب طلب تخطي المحطة',
      );
    }
  }

  Future<void> _handleSkipUnreachableStop(ResolvedTargetStop target) async {
    final tripId = widget.trip.id;
    if (tripId == null || _isConfirmingArrival || _flowCoordinator.isSkipInFlight) return;

    // Prevent a second skip submission while a request is pending Operations approval.
    final pendingSkip = Dp1StationFlowCoordinator.extractPendingSkipRequest(
      _activeTripSnapshot,
      lifecycleOverride: _currentLifecycle,
    );
    if (pendingSkip != null) {
      Fluttertoast.showToast(
        msg: 'يوجد طلب تخطي معلق بالفعل بانتظار موافقة العمليات',
        toastLength: Toast.LENGTH_LONG,
      );
      return;
    }

    int? plannedTripDetailId = target.detailId;
    if (plannedTripDetailId == null) {
      final details = StopProgressionHelper.canonicalDetails(_activeTripSnapshot);
      if (target.detailIndex != null &&
          target.detailIndex! >= 0 &&
          target.detailIndex! < details.length) {
        plannedTripDetailId = details[target.detailIndex!].id;
      }
    }

    final bool isResubmission = _flowCoordinator.hasPriorRejectionForDetail(plannedTripDetailId);

    final result = await SkipStopBottomSheet.show(
      context,
      plannedTripId: tripId,
      plannedTripDetailId: plannedTripDetailId,
      stopId: target.stopId,
      stopName: target.name,
      isLastStop: target.isLastStop,
      initialLat: isResubmission ? null : _currentPosition?.latitude,
      initialLng: isResubmission ? null : _currentPosition?.longitude,
      requireFreshEvidence: isResubmission,
      onSubmitWithRequestId: ({
        required int plannedTripId,
        int? plannedTripDetailId,
        int? stopId,
        required String reasonCode,
        String? reasonText,
        required double lat,
        required double lng,
        required String photoPath,
        required String clientRequestId,
      }) async {
        final submitted = await _flowCoordinator.executeSkipSubmit(
          sendSubmit: () => widget.viewModel.skipCurrentStopEndpoint(
            plannedTripId: plannedTripId,
            plannedTripDetailId: plannedTripDetailId,
            stopId: stopId,
            reasonCode: reasonCode,
            reasonText: reasonText,
            lat: lat,
            lng: lng,
            photoPath: photoPath,
            clientRequestId: clientRequestId,
          ),
        );
        return submitted ?? {'success': false, 'message': 'جاري إرسال الطلب بالفعل...'};
      },
    );

    if (!mounted) return;
    if (result != null && result['success'] == true) {
      _lastFetchedManifestStopKey = null;
      Fluttertoast.showToast(
        msg: result['message']?.toString() ??
            'تم إرسال طلب تخطي المحطة لإدارة العمليات وبانتظار الموافقة',
        toastLength: Toast.LENGTH_LONG,
      );
      await _performLifecycleSync(forceFresh: true);
    }
  }

  /// Shows the panels again (any touch) and restarts the hide countdown.
  void _showPanels() {
    _panelsHideTimer?.cancel();
    _panelsHideTimer = null;
    if (mounted && (!_panelsVisible || _showTapHint)) {
      setState(() {
        _panelsVisible = true;
        _showTapHint = false;
      });
    }
    _schedulePanelsHide();
  }

  void _schedulePanelsHide() {
    _panelsHideTimer?.cancel();
    _panelsHideTimer = null;
    final secs = MapAutoHidePrefs.seconds.value;
    if (secs <= 0) return;
    _panelsHideTimer = Timer(Duration(seconds: secs), () {
      _panelsHideTimer = null;
      // never hide while the driver has to act (near / at a stop, errors, skip request)
      if (!mounted || _panelsMustShow) return;
      setState(() {
        _panelsVisible = false;
        _showTapHint = true;
      });
      _tapHintTimer?.cancel();
      _tapHintTimer = Timer(const Duration(seconds: 4), () {
        if (mounted) setState(() => _showTapHint = false);
      });
    });
  }

  /// Big round button with a short word under it (easy to hit and to understand while driving).
  Widget _buildMapRoundButton({
    required Key key,
    required IconData icon,
    required Color iconColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          key: key,
          color: Colors.white,
          shape: const CircleBorder(),
          elevation: 6,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () {
              onTap();
              _showPanels();
            },
            child: SizedBox(
              width: 60.r,
              height: 60.r,
              child: Icon(icon, color: iconColor, size: 30.r),
            ),
          ),
        ),
        SizedBox(height: 4.h),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 1.h),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.92),
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: AppTheme.beepgoDarkNavy,
              fontSize: 11.sp,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),
        ),
      ],
    );
  }

  /// One tap turns the navigation voice off or back on.
  Widget _buildNavigationAudioControl() {
    return ValueListenableBuilder<DriverAudioMode>(
      valueListenable: _audioController.modeNotifier,
      builder: (context, mode, _) {
        final bool isOn = mode != DriverAudioMode.silent;
        return _buildMapRoundButton(
          key: const Key('nav_audio_toggle'),
          icon: isOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
          iconColor: isOn ? AppTheme.beepgoDarkNavy : AppTheme.error,
          label: isOn ? 'الصوت' : 'صامت',
          onTap: () => _audioController.setMode(
            isOn ? DriverAudioMode.silent : DriverAudioMode.allAudio,
          ),
        );
      },
    );
  }

  Future<void> _applyFollowCameraToView() async {
    final controller = _navigationViewController;
    if (controller == null) return;
    try {
      await controller.followMyLocation(CameraPerspective.tilted);
    } catch (_) {}
  }

  void _recenterCamera() {
    if (_navigationViewController != null) {
      _cameraFollowCoordinator.recenterNow();
    } else {
      Fluttertoast.showToast(msg: "جاري تحديد موقعك...");
    }
  }

  @override
  Widget build(BuildContext context) {
    NavigationPerfCounters.instance.recordNavRebuild();
    final loc = AppLocalizations.of(context);
    final resolvedTarget = _resolveCurrentTargetStop() ?? _currentTargetStop;
    final double? distanceToStopMeters = _getRealGpsDistanceToTargetStop(resolvedTarget);

    final String currentStopName = resolvedTarget?.name ?? "--";
    final String activePhase = _currentLifecycle?.tripPhase ??
        StopProgressionHelper.effectivePhase(_activeTripSnapshot);
    final bool isAtFinalStop = (activePhase == 'arrived_at_final_stop');

    final bool hasTargetCoordinates = resolvedTarget != null && resolvedTarget.hasValidCoordinates;
    final bool isWithinRadius = hasTargetCoordinates &&
        NavigationMetricsHelper.isWithinArrivalRadius(
          gpsDistanceMeters: distanceToStopMeters,
          radiusMeters: effectiveArrivalRadiusMeters,
        );

    final String remainingDistanceStr = NavigationMetricsHelper.formatDistanceDisplay(
      gpsDistanceMeters: distanceToStopMeters,
      sdkDistanceMeters: _sdkDistanceToNextStopMeters,
      hasPosition: _currentPosition != null,
    );

    final int? etaMinutes = NavigationMetricsHelper.computeDrivingEtaMinutes(
      sdkRemainingDurationSeconds: _sdkRemainingDurationSeconds,
    );
    final String etaStr = NavigationMetricsHelper.formatEtaDisplay(etaMinutes);

    _lastRenderedDistanceStr = remainingDistanceStr;
    _lastRenderedEtaStr = etaStr;
    _lastRenderedWithinRadius = isWithinRadius;
    _lastHadPosition = _currentPosition != null;

    final initialTarget = (resolvedTarget != null && resolvedTarget.hasValidCoordinates)
        ? gmaps.LatLng(resolvedTarget.lat!, resolvedTarget.lng!)
        : _initialCameraFallbackLatLng();

    final isWaitingAtStop = activePhase == 'at_stop_waiting';
    final bool isFinalStopSkippedReview =
        activePhase == StopSkipHelper.phaseFinalStopSkippedReview ||
            (_currentLifecycle?.isFinalStopSkippedReview ?? false);
    final PendingSkipRequestSummary? pendingSkipRequest =
        Dp1StationFlowCoordinator.extractPendingSkipRequest(
      _activeTripSnapshot,
      lifecycleOverride: _currentLifecycle,
    );
    final bool showStationBottomSheet =
        !isFinalStopSkippedReview &&
            (isWaitingAtStop || isAtFinalStop || _stationSheetExpanded) &&
            widget.trip.id != null;

    // panels always stay up while the driver has to read or press something
    final bool panelsMustShow = showStationBottomSheet ||
        isAtFinalStop ||
        isWaitingAtStop ||
        isFinalStopSkippedReview ||
        isWithinRadius ||
        _hasNavigationError ||
        pendingSkipRequest != null;
    if (panelsMustShow != _panelsMustShow) {
      _panelsMustShow = panelsMustShow;
      if (!panelsMustShow) {
        // driving again: show the panels, then hide them after the usual wait
        WidgetsBinding.instance.addPostFrameCallback((_) => _showPanels());
      }
    }
    final bool panelsShown =
        panelsMustShow || _panelsVisible || MapAutoHidePrefs.seconds.value <= 0;
    const Duration panelAnim = Duration(milliseconds: 250);
    final double bottomSafe = MediaQuery.of(context).padding.bottom;
    // when our panels are hidden the buttons sit above Google's own bottom bar
    final double buttonsBottom = showStationBottomSheet
        ? 250.h
        : (panelsShown ? 130.h : 96.h + bottomSafe);

    return Scaffold(
      body: Listener(
        // any touch brings the panels back (the map still gets the gesture)
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _showPanels(),
        child: Stack(
        children: [
          // REAL GOOGLE NAVIGATION VIEW (built once: the panels above it rebuild often,
          // the map platform view itself never needs to)
          _cachedMapView ??= GoogleMapsNavigationView(
            onViewCreated: (GoogleNavigationViewController controller) {
              _navigationViewController = controller;
              _cameraFollowCoordinator.recenterNow();
            },
            onCameraMoveStarted: (CameraPosition _, bool gesture) {
              if (gesture) {
                _cameraFollowCoordinator.onUserPanStarted();
              }
            },
            onCameraIdle: (CameraPosition _) {
              _cameraFollowCoordinator.onUserPanEnded();
            },
            onCameraStartedFollowingLocation: (CameraPosition _) {
              _cameraFollowCoordinator.onFollowingStarted();
            },
            onCameraStoppedFollowingLocation: (CameraPosition _) {
              if (!_cameraFollowCoordinator.isPausedByUser) {
                _cameraFollowCoordinator.onUserPanStarted();
              }
            },
            initialCameraPosition: CameraPosition(
              target: LatLng(latitude: initialTarget.latitude, longitude: initialTarget.longitude),
              zoom: 16.0,
            ),
          ),

          // TOP RESPONSIVE STATUS BANNER (Fixes OVERFLOWED BY 86 PIXELS)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !panelsShown,
              child: AnimatedSlide(
                offset: panelsShown ? Offset.zero : const Offset(0, -1.3),
                duration: panelAnim,
                curve: Curves.easeOut,
                child: AnimatedOpacity(
                  opacity: panelsShown ? 1 : 0,
                  duration: panelAnim,
                  child: SafeArea(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                child: Directionality(
                  textDirection: TextDirection.rtl,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Turn-by-Turn Responsive Card
                      Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          color: AppTheme.beepgoDarkNavy,
                          borderRadius: BorderRadius.circular(16.r),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: EdgeInsets.all(10.w),
                              decoration: BoxDecoration(
                                color: AppTheme.beepgoAccentYellow,
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              child: Icon(
                                Icons.navigation,
                                color: Colors.white,
                                size: 24.sp,
                              ),
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    "${loc?.nextStop ?? 'المحطة التالية'}: $currentStopName",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                      height: 1.25,
                                    ),
                                    maxLines: 2,
                                    softWrap: true,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  SizedBox(height: 4.h),
                                  Wrap(
                                    spacing: 12.w,
                                    runSpacing: 4.h,
                                    children: [
                                      Text(
                                        "${loc?.remainingDistance ?? 'المسافة'}: $remainingDistanceStr",
                                        style: TextStyle(color: Colors.white.withOpacity(0.8), fontSize: 12.sp),
                                      ),
                                      Text(
                                        "${loc?.estimatedTime ?? 'الوقت المتوقع'}: $etaStr",
                                        style: TextStyle(color: AppTheme.beepgoAccentYellow, fontSize: 12.sp, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              constraints: const BoxConstraints(),
                              padding: EdgeInsets.all(4.w),
                              tooltip: "فتح في Google Maps",
                              icon: const Icon(Icons.map_outlined, color: Colors.white),
                              onPressed: _openExternalGoogleMaps,
                            ),
                            SizedBox(width: 4.w),
                            IconButton(
                              constraints: const BoxConstraints(),
                              padding: EdgeInsets.all(4.w),
                              icon: const Icon(Icons.close, color: Colors.white),
                              onPressed: widget.onExitNavigation,
                            ),
                          ],
                        ),
                      ),
                      if (_hasNavigationError) ...[
                        SizedBox(height: 8.h),
                        NavigationRecoveryBanner(
                          errorDetail: _navigationErrorMessage,
                          isRetrying: _isRetryingNavigation,
                          onRetry: _retryNavigationSetup,
                          onOpenGoogleMaps: _openExternalGoogleMaps,
                        ),
                      ],
                      if (pendingSkipRequest != null) ...[
                        SizedBox(height: 8.h),
                        PendingSkipBanner(
                          request: pendingSkipRequest,
                          isWithdrawing: _isWithdrawingSkip,
                          onWithdraw: () => _handleWithdrawPendingSkip(pendingSkipRequest.id),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
                ),
              ),
            ),
          ),

          // "tap to show" hint right after the panels hide
          if (_showTapHint && !panelsShown)
            Positioned(
              top: MediaQuery.of(context).padding.top + 12.h,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: AppTheme.beepgoDarkNavy.withOpacity(0.88),
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      textDirection: TextDirection.rtl,
                      children: [
                        Icon(Icons.touch_app_rounded, color: AppTheme.gold, size: 18.r),
                        SizedBox(width: 6.w),
                        Text(
                          'المس الشاشة لإظهار التفاصيل',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // SOUND ON / OFF (one tap) — always on screen
          AnimatedPositioned(
            duration: panelAnim,
            bottom: buttonsBottom,
            left: 16.w,
            child: _buildNavigationAudioControl(),
          ),

          // RECENTER — always on screen
          AnimatedPositioned(
            duration: panelAnim,
            bottom: buttonsBottom,
            right: 16.w,
            child: _buildMapRoundButton(
              key: const Key('nav_recenter'),
              icon: Icons.my_location_rounded,
              iconColor: AppTheme.beepgoDarkNavy,
              label: 'موقعي',
              onTap: _recenterCamera,
            ),
          ),

          // D-26 & DP-1 BOTTOM SHEET (When arrived/blocked at station, map stays mounted in background)
          if (showStationBottomSheet)
            Positioned.fill(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: StationPassengersBottomSheet(
                  plannedTripId: widget.trip.id!,
                  stopName: currentStopName,
                  isFinalStop: isAtFinalStop,
                  waitingSecondsLeft: _waitingSecondsLeft,
                  canDepartOverride: _currentLifecycle?.isExplicitDeparture == true
                      ? _currentLifecycle?.canDepart
                      : null,
                  departBlockers: _currentLifecycle?.departBlockers ?? const [],
                  isDeparting: _isDepartingStop,
                  isExplicitDeparture: _currentLifecycle?.isExplicitDeparture ?? false,
                  initiallyExpanded: _stationSheetExpanded,
                  onContinueTrip: _handleDepartStop,
                  onEndTrip: _endTripFromButton,
                ),
              ),
            )
          else
            // BOTTOM CARD (Arrival Confirmation when en route)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: !panelsShown,
                child: AnimatedSlide(
                  offset: panelsShown ? Offset.zero : const Offset(0, 1.3),
                  duration: panelAnim,
                  curve: Curves.easeOut,
                  child: AnimatedOpacity(
                    opacity: panelsShown ? 1 : 0,
                    duration: panelAnim,
                    child: SafeArea(
                child: Container(
                  padding: EdgeInsets.all(16.w),
                  margin: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20.r),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.15),
                        blurRadius: 15,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: Directionality(
                    textDirection: TextDirection.rtl,
                    child: ValueListenableBuilder<int>(
                      valueListenable: _bottomCardTick,
                      builder: (context, _, __) {
                        if (isFinalStopSkippedReview) {
                          return _buildFinalStopSkippedReviewCard();
                        }
                        if (isAtFinalStop) {
                          return _buildFinalStopEndTripCard(currentStopName);
                        }
                        if (isWaitingAtStop) {
                          return _buildWaitingStateCard(currentStopName);
                        }
                        final String? stopPlannedTimeStr = resolvedTarget?.plannedTimestamp;
                        final scheduledDt = Tools.safeParseTripDateTime(
                          _activeTripSnapshot.plannedDate,
                          stopPlannedTimeStr,
                        );
                        final nowCairo = TimeUtils.egyptNow();
                        final bool isEarly = scheduledDt != null && scheduledDt.isAfter(nowCairo);
                        final int earlySecondsLeft =
                            isEarly ? scheduledDt.difference(nowCairo).inSeconds : 0;
                        final int earlyMinutesLeft = (earlySecondsLeft / 60).ceil();
                        _wasTargetEarly = isEarly;
                        final bool canConfirmArrival =
                            hasTargetCoordinates && isWithinRadius && !isEarly;

                        return _buildArrivalButtonCard(
                          canConfirmArrival: canConfirmArrival,
                          isWithinRadius: isWithinRadius,
                          isEarly: isEarly,
                          earlyMinutesLeft: earlyMinutesLeft,
                          remainingDistanceStr: remainingDistanceStr,
                          resolvedTarget: resolvedTarget,
                        );
                      },
                    ),
                  ),
                ),
              ),
                  ),
                ),
              ),
            ),
        ],
      ),
      ),
    );
  }

  Widget _buildArrivalButtonCard({
    required bool canConfirmArrival,
    required bool isWithinRadius,
    required bool isEarly,
    required int earlyMinutesLeft,
    required String remainingDistanceStr,
    ResolvedTargetStop? resolvedTarget,
  }) {
    String? earlyCountdownText;
    if (isEarly) {
      earlyCountdownText = "ميعاد المحطة بعد: ${Tools.formatDurationArabic(earlyMinutesLeft)} لتأكيد الوصول";
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!isWithinRadius) ...[
          Text(
            "يمكن تأكيد الوصول عند الاقتراب لمسافة ${effectiveArrivalRadiusMeters.toInt()} متر من المحطة",
            style: TextStyle(
              color: AppTheme.normalGrey,
              fontSize: 12.sp,
              fontFamily: 'Cairo',
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 4.h),
          Text(
            "المسافة إلى المحطة: $remainingDistanceStr",
            style: TextStyle(
              color: AppTheme.beepgoDarkNavy,
              fontSize: 13.sp,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 10.h),
        ] else if (isEarly) ...[
          Text(
            "المسافة: $remainingDistanceStr (وصلت مبكراً)",
            style: TextStyle(
              color: AppTheme.beepgoAccentYellow,
              fontSize: 13.sp,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 6.h),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF9E6),
              borderRadius: BorderRadius.circular(10.r),
              border: Border.all(color: AppTheme.beepgoAccentYellow.withOpacity(0.5)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.schedule, color: AppTheme.beepgoDarkNavy, size: 18.sp),
                SizedBox(width: 8.w),
                Flexible(
                  child: Text(
                    earlyCountdownText ?? "في انتظار الموعد المحدد",
                    style: TextStyle(
                      color: AppTheme.beepgoDarkNavy,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 10.h),
        ] else ...[
          Text(
            "المسافة: $remainingDistanceStr",
            style: TextStyle(
              color: const Color(0xFF16A34A),
              fontSize: 13.sp,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 8.h),
        ],
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: canConfirmArrival ? const Color(0xFF16A34A) : const Color(0xFFE2E8F0),
            disabledBackgroundColor: const Color(0xFFE2E8F0),
            minimumSize: Size(double.infinity, 50.h),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.r),
            ),
            elevation: 0,
          ),
          onPressed: (canConfirmArrival && !_isConfirmingArrival) ? _handleConfirmArrival : null,
          child: _isConfirmingArrival
              ? SizedBox(
                  width: 20.w,
                  height: 20.h,
                  child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : Text(
                  isEarly && isWithinRadius ? "في انتظار موعد المحطة" : "تم الوصول",
                  style: TextStyle(
                    color: canConfirmArrival ? Colors.white : AppTheme.normalGrey,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
        ),
        if (resolvedTarget != null && widget.trip.id != null) ...[
          SizedBox(height: 8.h),
          Builder(
            builder: (_) {
              final hasPendingSkip = Dp1StationFlowCoordinator.extractPendingSkipRequest(
                    _activeTripSnapshot,
                    lifecycleOverride: _currentLifecycle,
                  ) !=
                  null;
              return OutlinedButton.icon(
                key: const ValueKey('skip_unreachable_stop_btn'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFB45309),
                  side: const BorderSide(color: Color(0xFFF59E0B), width: 1.2),
                  minimumSize: Size(double.infinity, 44.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
                onPressed: (_isConfirmingArrival || hasPendingSkip)
                    ? null
                    : () => _handleSkipUnreachableStop(resolvedTarget),
                icon: Icon(
                  hasPendingSkip ? Icons.hourglass_top_rounded : Icons.alt_route,
                  size: 18.sp,
                ),
                label: Text(
                  hasPendingSkip ? "بانتظار موافقة العمليات" : "إرسال طلب تخطي المحطة",
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _buildFinalStopSkippedReviewCard() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('nav_final_stop_skipped_review_card'),
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: const Color(0xFFD97706)),
          ),
          child: Row(
            children: [
              Icon(Icons.alt_route, color: const Color(0xFFB45309), size: 22.sp),
              SizedBox(width: 10.w),
              Expanded(
                child: Text(
                  "تم توثيق تعذر الوصول للمحطة الأخيرة. الرحلة متوقفة بانتظار مراجعة وإغلاق فريق العمليات ولن يتم احتساب الإنهاء تلقائياً.",
                  style: TextStyle(
                    color: const Color(0xFF92400E),
                    fontSize: 12.5.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 10.h),
        ElevatedButton(
          onPressed: widget.onExitNavigation,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.beepgoDarkNavy,
            minimumSize: Size(double.infinity, 46.h),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.r),
            ),
          ),
          child: Text(
            "العودة لشاشة الرحلة",
            style: TextStyle(
              color: Colors.white,
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFinalStopEndTripCard(String stopName) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.flag_circle_rounded, color: const Color(0xFF16A34A), size: 24.sp),
            SizedBox(width: 8.w),
            Flexible(
              child: Text(
                "وصلت إلى المحطة النهائية: $stopName",
                style: TextStyle(
                  color: AppTheme.beepgoDarkNavy,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
        SizedBox(height: 12.h),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFDC2626),
            foregroundColor: Colors.white,
            minimumSize: Size(double.infinity, 50.h),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.r),
            ),
            elevation: 0,
          ),
          onPressed: _endTripFromButton,
          child: Text(
            "إنهاء الرحلة",
            style: TextStyle(
              color: Colors.white,
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWaitingStateCard(String stopName) {
    final mins = (_waitingSecondsLeft / 60).floor().toString().padLeft(2, '0');
    final secs = (_waitingSecondsLeft % 60).toString().padLeft(2, '0');

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, color: const Color(0xFF16A34A), size: 22.sp),
            SizedBox(width: 8.w),
            Expanded(
              child: Text(
                "✅ تم الوصول إلى المحطة: $stopName",
                style: TextStyle(
                  color: AppTheme.beepgoDarkNavy,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        SizedBox(height: 12.h),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 8.h),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8EE),
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: const Color(0xFFF5A114)),
          ),
          child: Column(
            children: [
              Text(
                "وقت الانتظار في المحطة",
                style: TextStyle(
                  color: AppTheme.normalGrey,
                  fontSize: 12.sp,
                  fontFamily: 'Cairo',
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                "$mins:$secs",
                style: TextStyle(
                  color: const Color(0xFFF5A114),
                  fontSize: 26.sp,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 10.h),
        Text(
          "سيتم بدء التوجه للمحطة التالية بعد انتهاء وقت الانتظار",
          style: TextStyle(
            color: AppTheme.normalGrey,
            fontSize: 12.sp,
            fontFamily: 'Cairo',
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
