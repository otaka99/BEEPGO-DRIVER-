import 'package:flutter/foundation.dart';

import '../model/trip.dart';
import '../model/trip_details.dart';
import 'stop_progression_helper.dart';

/// Lightweight debug-only counters to verify navigation hot-path work per minute (D-16 / D-23).
/// No analytics SDK; no logging emitted in release builds.
class NavigationPerfCounters {
  NavigationPerfCounters._();
  static final NavigationPerfCounters instance = NavigationPerfCounters._();

  int lifecycleFetchRequests = 0;
  int lifecycleFetchCoalesced = 0;
  int passengerRefreshRequests = 0;
  int passengerRefreshSkippedWhileNavigating = 0;
  int navDestinationUpdates = 0;
  int deviationCalculations = 0;
  int navWidgetRebuilds = 0;

  DateTime _windowStart = DateTime.now();

  void reset() {
    lifecycleFetchRequests = 0;
    lifecycleFetchCoalesced = 0;
    passengerRefreshRequests = 0;
    passengerRefreshSkippedWhileNavigating = 0;
    navDestinationUpdates = 0;
    deviationCalculations = 0;
    navWidgetRebuilds = 0;
    _windowStart = DateTime.now();
  }

  void recordLifecycleFetch() {
    if (!kDebugMode) return;
    lifecycleFetchRequests++;
    _maybeLogSummary();
  }

  void recordLifecycleCoalesced() {
    if (!kDebugMode) return;
    lifecycleFetchCoalesced++;
  }

  void recordPassengerRefresh() {
    if (!kDebugMode) return;
    passengerRefreshRequests++;
    _maybeLogSummary();
  }

  void recordPassengerRefreshSkipped() {
    if (!kDebugMode) return;
    passengerRefreshSkippedWhileNavigating++;
  }

  void recordNavDestinationUpdate() {
    if (!kDebugMode) return;
    navDestinationUpdates++;
    _maybeLogSummary();
  }

  void recordNavRebuild() {
    if (!kDebugMode) return;
    navWidgetRebuilds++;
    _maybeLogSummary();
  }

  void _maybeLogSummary() {
    if (!kDebugMode) return;
    final elapsed = DateTime.now().difference(_windowStart);
    if (elapsed.inSeconds < 60) return;

    debugPrint(
      '[NavPerf 60s] lifecycleFetch=$lifecycleFetchRequests '
      'coalesced=$lifecycleFetchCoalesced '
      'passengerRefresh=$passengerRefreshRequests '
      'passengerSkipped=$passengerRefreshSkippedWhileNavigating '
      'navDestUpdates=$navDestinationUpdates '
      'deviationCalc=$deviationCalculations '
      'navRebuilds=$navWidgetRebuilds',
    );
    reset();
  }
}

/// Compares trip snapshots to skip redundant UI/ViewModel notifications when polling returns identical data.
class TripSnapshotComparator {
  TripSnapshotComparator._();

  static bool hasMeaningfulChange(Trip? previous, Trip next) {
    if (previous == null) return true;
    if (previous.id != next.id) return true;
    if (previous.status != next.status) return true;
    if (previous.startedAt != next.startedAt) return true;
    if (previous.endedAt != next.endedAt) return true;
    if (previous.movementStartedAt != next.movementStartedAt) return true;
    if (previous.cancelled != next.cancelled) return true;
    if (previous.reservedSeats != next.reservedSeats) return true;
    if (previous.emergencyRequest?.status != next.emergencyRequest?.status) return true;

    final prevLc = previous.lifecycle;
    final nextLc = next.lifecycle;
    if ((prevLc == null) != (nextLc == null)) return true;
    if (prevLc != null && nextLc != null) {
      if (prevLc.tripPhase != nextLc.tripPhase) return true;
      if (prevLc.customerStatusCode != nextLc.customerStatusCode) return true;
      if (prevLc.currentDetailId != nextLc.currentDetailId) return true;
      if (prevLc.nextDetailId != nextLc.nextDetailId) return true;
      if (prevLc.currentStop?['id']?.toString() != nextLc.currentStop?['id']?.toString()) return true;
      if (prevLc.nextStop?['id']?.toString() != nextLc.nextStop?['id']?.toString()) return true;
      if (prevLc.canDepart != nextLc.canDepart) return true;
      if (prevLc.departBlockers.length != nextLc.departBlockers.length) return true;
      if (prevLc.lifecycleMode != nextLc.lifecycleMode) return true;
      if (prevLc.pendingSkipRequest?.id != nextLc.pendingSkipRequest?.id) return true;
      if (prevLc.pendingSkipRequest?.status != nextLc.pendingSkipRequest?.status) return true;
      if (prevLc.lastSkipRequestDecision?.id != nextLc.lastSkipRequestDecision?.id) return true;
      if (prevLc.lastSkipRequestDecision?.status != nextLc.lastSkipRequestDecision?.status) return true;
      if (prevLc.lastSkipRequestDecision?.driverAcknowledgedAt != nextLc.lastSkipRequestDecision?.driverAcknowledgedAt) return true;
      if (prevLc.canStartNow != nextLc.canStartNow) return true;
      if (prevLc.requiresLateStartApproval != nextLc.requiresLateStartApproval) return true;
      if (prevLc.lateStartRequestStatus != nextLc.lateStartRequestStatus) return true;
      if (prevLc.waitingUntil != nextLc.waitingUntil) return true;
      if (prevLc.arrivalRadiusMeters != nextLc.arrivalRadiusMeters) return true;
      // Only treat waitingSecondsRemaining difference as meaningful if > 2s drift from local timer
      if ((prevLc.waitingSecondsRemaining - nextLc.waitingSecondsRemaining).abs() > 2) {
        return true;
      }
    }

    final prevDetails = previous.plannedTripDetail?.whereType<TripDetails>().toList() ?? const [];
    final nextDetails = next.plannedTripDetail?.whereType<TripDetails>().toList() ?? const [];
    if (prevDetails.length != nextDetails.length) return true;
    for (int i = 0; i < prevDetails.length; i++) {
      if (prevDetails[i].id != nextDetails[i].id) return true;
      if (prevDetails[i].sequence != nextDetails[i].sequence) return true;
      if (prevDetails[i].stopId != nextDetails[i].stopId) return true;
      if (prevDetails[i].actualTimestamp != nextDetails[i].actualTimestamp) return true;
      if (prevDetails[i].arrivedAt != nextDetails[i].arrivedAt) return true;
      if (prevDetails[i].departedAt != nextDetails[i].departedAt) return true;
      if (prevDetails[i].isSkipped != nextDetails[i].isSkipped) return true;
      if (prevDetails[i].skippedAt != nextDetails[i].skippedAt) return true;
      if (prevDetails[i].plannedTimeStamp != nextDetails[i].plannedTimeStamp) return true;
    }

    return false;
  }
}

/// Policy deciding when passenger manifest refresh is operationally needed during navigation,
/// and the adaptive lifecycle polling cadence.
class NavigationRefreshPolicy {
  NavigationRefreshPolicy._();

  static const Duration movingPollInterval = Duration(seconds: 10);
  static const Duration waitingAtStopPollInterval = Duration(seconds: 5);

  static Duration syncIntervalForPhase(String phase) {
    if (phase == 'at_stop_waiting' || phase == 'arrived_at_final_stop') {
      return waitingAtStopPollInterval;
    }
    return movingPollInterval;
  }

  /// Determines whether `fetchPassengerManifest` should run after a trip snapshot update.
  ///
  /// When [isInternalNavigationActive] is true and the driver is en route (`moving_*` / `not_started`),
  /// repeated background polls do not hit the passenger manifest endpoint unless:
  /// - [forceRefresh] is requested (e.g., explicit load, post-arrival confirmation, passenger action)
  /// - the trip transitioned into an active station phase (`at_stop_waiting` / `arrived_at_final_stop`)
  /// - the target stop changed
  static bool shouldRefreshPassengerManifest({
    required bool isInternalNavigationActive,
    required bool hasLoadedManifestForTrip,
    required Trip? previousTrip,
    required Trip nextTrip,
    bool forceRefresh = false,
  }) {
    if (nextTrip.endedAt != null || (nextTrip.cancelled ?? false)) {
      return false;
    }
    if (forceRefresh) {
      return true;
    }

    final nextPhase = StopProgressionHelper.effectivePhase(nextTrip);
    final prevPhase = previousTrip != null
        ? StopProgressionHelper.effectivePhase(previousTrip)
        : null;
    final prevStopId = previousTrip?.lifecycle?.currentStop?['id']?.toString();
    final nextStopId = nextTrip.lifecycle?.currentStop?['id']?.toString();
    final stopOrPhaseTransitioned = prevPhase != nextPhase || prevStopId != nextStopId;

    if (!isInternalNavigationActive) {
      // Passenger workflow screen may be visible: fetch if never loaded or trip meaningfully changed.
      return !hasLoadedManifestForTrip ||
          TripSnapshotComparator.hasMeaningfulChange(previousTrip, nextTrip);
    }

    // Internal navigation screen is open (passenger list screen is hidden):
    // Skip high-frequency manifest polling while driving between stops.
    final isStationPhase =
        nextPhase == 'at_stop_waiting' || nextPhase == 'arrived_at_final_stop';
    if (isStationPhase && (stopOrPhaseTransitioned || !hasLoadedManifestForTrip)) {
      return true;
    }

    return false;
  }
}
