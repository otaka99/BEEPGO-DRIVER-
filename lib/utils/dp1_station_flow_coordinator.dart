import 'package:beepgo_driver/model/stop_skip_request.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/model/trip_lifecycle.dart';
import 'package:beepgo_driver/utils/stop_progression_helper.dart';

enum ConfirmArrivalOutcome {
  ignoredInFlight,
  arrived,
  alreadyArrived,
  requiresResync,
  requiresDeparture,
  blocked,
  failed,
}

class ConfirmArrivalResult {
  final ConfirmArrivalOutcome outcome;
  final Map<String, dynamic> response;

  const ConfirmArrivalResult(this.outcome, this.response);
}

enum DepartStopOutcome {
  ignoredInFlight,
  departed,
  blocked,
  waitWindowActive,
  failed,
}

class DepartStopResult {
  final DepartStopOutcome outcome;
  final Map<String, dynamic> response;

  const DepartStopResult(this.outcome, this.response);
}

/// DP-1 pure flow coordinator for station arrival, explicit departure,
/// pending skip requests, double-tap guards, and C6 sync-based decision recovery.
class Dp1StationFlowCoordinator {
  bool _arrivalInFlight = false;
  bool _departInFlight = false;
  bool _skipInFlight = false;
  bool _withdrawInFlight = false;

  int? _pendingDepartDetailId;
  String? _pendingDepartRequestId;
  int _requestCounter = 0;

  final Set<int> _handledDecisionIds = <int>{};
  final Set<int> _rejectedDetailIds = <int>{};

  bool get isArrivalInFlight => _arrivalInFlight;
  bool get isDepartInFlight => _departInFlight;
  bool get isSkipInFlight => _skipInFlight;
  bool get isWithdrawInFlight => _withdrawInFlight;

  String? get currentPendingDepartRequestId => _pendingDepartRequestId;

  bool hasPriorRejectionForDetail(int? detailId) {
    return detailId != null && _rejectedDetailIds.contains(detailId);
  }

  /// Returns a stable `request_id` for retries of departing the same detail.
  String requestIdForDetail(int plannedTripId, int detailId) {
    if (_pendingDepartDetailId == detailId && _pendingDepartRequestId != null) {
      return _pendingDepartRequestId!;
    }
    _requestCounter++;
    _pendingDepartDetailId = detailId;
    _pendingDepartRequestId =
        'dep-$plannedTripId-$detailId-${DateTime.now().microsecondsSinceEpoch}-$_requestCounter';
    return _pendingDepartRequestId!;
  }

  void clearDepartRequestId() {
    _pendingDepartDetailId = null;
    _pendingDepartRequestId = null;
  }

  /// Extracts the active pending skip request (if any) from lifecycle or details.
  static PendingSkipRequestSummary? extractPendingSkipRequest(
    Trip trip, {
    TripLifecycle? lifecycleOverride,
  }) {
    final lc = lifecycleOverride ?? trip.lifecycle;
    if (lc?.pendingSkipRequest != null && lc!.pendingSkipRequest!.status == 'pending') {
      return lc.pendingSkipRequest;
    }
    for (final d in StopProgressionHelper.canonicalDetails(trip)) {
      final sr = d.skipRequest;
      if (sr != null && sr.isPending) {
        return PendingSkipRequestSummary(
          id: sr.id,
          plannedTripDetailId: sr.plannedTripDetailId ?? d.id,
          stopId: sr.stopId ?? d.stopId ?? d.stop?.id,
          stopName: sr.stopName ?? d.stop?.name,
          status: sr.status,
          reasonCode: sr.reasonCode,
          reasonText: sr.reasonText,
          requestedAt: sr.requestedAt,
          escalatedAt: sr.escalatedAt,
          isFinalStop: sr.isFinalStop,
        );
      }
    }
    return null;
  }

  /// Extracts the most relevant unacknowledged skip decision from lifecycle,
  /// trip details, or an explicit list of skip requests fetched from the server.
  static SkipRequestDecision? extractUnacknowledgedDecision(
    Trip trip, {
    TripLifecycle? lifecycleOverride,
    List<StopSkipRequest>? serverSkipRequests,
  }) {
    final lc = lifecycleOverride ?? trip.lifecycle;
    final fromLc = lc?.lastSkipRequestDecision;
    if (fromLc != null && fromLc.isUnacknowledged && (fromLc.isApproved || fromLc.isRejected)) {
      return fromLc;
    }

    if (serverSkipRequests != null) {
      for (final req in serverSkipRequests) {
        if (req.isDecided && req.isUnacknowledged) {
          return SkipRequestDecision(
            id: req.id,
            plannedTripDetailId: req.plannedTripDetailId,
            stopId: req.stopId,
            stopName: req.stopName,
            status: req.status,
            reviewNote: req.reviewNote,
            reviewedAt: req.reviewedAt,
            driverAcknowledgedAt: req.driverAcknowledgedAt,
            isFinalStop: req.isFinalStop,
          );
        }
      }
    }

    for (final d in StopProgressionHelper.canonicalDetails(trip)) {
      final sr = d.skipRequest;
      if (sr != null && sr.isDecided && sr.isUnacknowledged) {
        return SkipRequestDecision(
          id: sr.id,
          plannedTripDetailId: sr.plannedTripDetailId ?? d.id,
          stopId: sr.stopId ?? d.stopId ?? d.stop?.id,
          stopName: sr.stopName ?? d.stop?.name,
          status: sr.status,
          reviewNote: sr.reviewNote,
          reviewedAt: sr.reviewedAt,
          driverAcknowledgedAt: sr.driverAcknowledgedAt,
          isFinalStop: sr.isFinalStop,
        );
      }
    }
    return null;
  }

  /// Executes `confirm-arrival` with single-flight guard and explicit `planned_trip_detail_id`.
  Future<ConfirmArrivalResult> executeConfirmArrival({
    required int plannedTripId,
    required int? plannedTripDetailId,
    required double lat,
    required double lng,
    required Future<Map<String, dynamic>> Function({
      required int plannedTripId,
      required int? plannedTripDetailId,
      required double lat,
      required double lng,
    }) sendConfirmArrival,
    required Future<void> Function() onResync,
  }) async {
    if (_arrivalInFlight) {
      return const ConfirmArrivalResult(ConfirmArrivalOutcome.ignoredInFlight, {});
    }
    _arrivalInFlight = true;
    try {
      final res = await sendConfirmArrival(
        plannedTripId: plannedTripId,
        plannedTripDetailId: plannedTripDetailId,
        lat: lat,
        lng: lng,
      );

      if (res['success'] == true) {
        final already = res['already_arrived'] == true;
        return ConfirmArrivalResult(
          already ? ConfirmArrivalOutcome.alreadyArrived : ConfirmArrivalOutcome.arrived,
          res,
        );
      }

      final code = res['code']?.toString() ?? '';
      if (code == 'ARRIVAL_DETAIL_ID_REQUIRED' || code == 'ARRIVAL_TARGET_MISMATCH') {
        await onResync();
        return ConfirmArrivalResult(ConfirmArrivalOutcome.requiresResync, res);
      }
      if (code == 'STOP_DEPARTURE_REQUIRED') {
        await onResync();
        return ConfirmArrivalResult(ConfirmArrivalOutcome.requiresDeparture, res);
      }
      if (code == 'STOP_PASSENGERS_PENDING' ||
          code == 'STOP_CASH_COLLECTION_PENDING' ||
          code == 'STOP_ALIGHTING_PENDING') {
        return ConfirmArrivalResult(ConfirmArrivalOutcome.blocked, res);
      }
      return ConfirmArrivalResult(ConfirmArrivalOutcome.failed, res);
    } finally {
      _arrivalInFlight = false;
    }
  }

  /// Executes `depart-stop` with single-flight guard and stable `request_id` across retries.
  /// Never advances local tracker state on failure or timeout.
  Future<DepartStopResult> executeDepartStop({
    required int plannedTripId,
    required int plannedTripDetailId,
    int? stopId,
    required StopProgressionTracker tracker,
    required Future<Map<String, dynamic>> Function({
      required int plannedTripId,
      required int plannedTripDetailId,
      required String requestId,
    }) sendDepartStop,
    required Future<void> Function() onResync,
  }) async {
    if (_departInFlight) {
      return const DepartStopResult(DepartStopOutcome.ignoredInFlight, {});
    }
    _departInFlight = true;
    final reqId = requestIdForDetail(plannedTripId, plannedTripDetailId);
    try {
      final res = await sendDepartStop(
        plannedTripId: plannedTripId,
        plannedTripDetailId: plannedTripDetailId,
        requestId: reqId,
      );

      if (res['success'] == true) {
        tracker.recordDepartedDetail(plannedTripDetailId, stopId: stopId);
        clearDepartRequestId();
        return DepartStopResult(DepartStopOutcome.departed, res);
      }

      final code = res['code']?.toString() ?? '';
      await onResync();
      if (code == 'STOP_WAIT_WINDOW_ACTIVE') {
        return DepartStopResult(DepartStopOutcome.waitWindowActive, res);
      }
      if (code == 'STOP_PASSENGERS_PENDING' ||
          code == 'STOP_CASH_COLLECTION_PENDING' ||
          code == 'STOP_ALIGHTING_PENDING') {
        return DepartStopResult(DepartStopOutcome.blocked, res);
      }
      return DepartStopResult(DepartStopOutcome.failed, res);
    } catch (_) {
      // Network failure or timeout: stay on station and re-sync, never advance locally.
      await onResync();
      return const DepartStopResult(
        DepartStopOutcome.failed,
        {'success': false, 'message': 'تعذر تأكيد المغادرة. جاري إعادة المزامنة...'},
      );
    } finally {
      _departInFlight = false;
    }
  }

  /// Executes skip submission with single-flight guard (double-tap protection).
  Future<Map<String, dynamic>?> executeSkipSubmit({
    required Future<Map<String, dynamic>> Function() sendSubmit,
  }) async {
    if (_skipInFlight) return null;
    _skipInFlight = true;
    try {
      return await sendSubmit();
    } finally {
      _skipInFlight = false;
    }
  }

  /// Executes skip withdrawal with single-flight guard.
  Future<Map<String, dynamic>?> executeWithdrawSkip({
    required int requestId,
    required Future<Map<String, dynamic>> Function(int requestId) sendWithdraw,
    required Future<void> Function() onResync,
  }) async {
    if (_withdrawInFlight) return null;
    _withdrawInFlight = true;
    try {
      final res = await sendWithdraw(requestId);
      await onResync();
      return res;
    } finally {
      _withdrawInFlight = false;
    }
  }

  /// Processes any unacknowledged skip decision recovered by sync (C6).
  /// - Approved: auto-acknowledges and calls `onApproved`.
  /// - Rejected: records prior rejection (for fresh-evidence resubmission),
  ///   shows one-time dialog via `onRejected`, then acknowledges.
  Future<bool> processRecoveredDecision({
    required Trip trip,
    TripLifecycle? lifecycleOverride,
    List<StopSkipRequest>? serverSkipRequests,
    required Future<void> Function(int requestId) sendAcknowledge,
    required Future<void> Function(SkipRequestDecision decision) onApproved,
    required Future<void> Function(SkipRequestDecision decision) onRejected,
  }) async {
    final decision = extractUnacknowledgedDecision(
      trip,
      lifecycleOverride: lifecycleOverride,
      serverSkipRequests: serverSkipRequests,
    );
    if (decision == null || decision.id <= 0) return false;
    if (_handledDecisionIds.contains(decision.id)) return false;

    _handledDecisionIds.add(decision.id);
    if (decision.isRejected && decision.plannedTripDetailId != null) {
      _rejectedDetailIds.add(decision.plannedTripDetailId!);
    }

    if (decision.isApproved) {
      await sendAcknowledge(decision.id);
      await onApproved(decision);
      return true;
    }

    if (decision.isRejected) {
      await onRejected(decision);
      await sendAcknowledge(decision.id);
      return true;
    }

    return false;
  }

  void reset() {
    _arrivalInFlight = false;
    _departInFlight = false;
    _skipInFlight = false;
    _withdrawInFlight = false;
    clearDepartRequestId();
    _handledDecisionIds.clear();
    _rejectedDetailIds.clear();
  }
}
