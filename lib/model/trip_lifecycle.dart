import 'package:beepgo_driver/model/stop_skip_request.dart';

class TripLifecycle {
  final String? scheduledStartTime;
  final bool canStartNow;
  final bool requiresLateStartApproval;
  final String lateStartRequestStatus; // 'none', 'pending', 'approved', 'rejected'
  final bool lateStartApproved;
  final String? movementStartedAt;
  final String? firstStopArrivalDeadline;
  final int firstStopSecondsRemaining;
  final int stationWaitMinutes;
  final double arrivalRadiusMeters;
  final String tripPhase; // 'not_started', 'late_start_pending', 'moving_to_first_stop', 'moving_between_stops', 'at_stop_waiting', 'arrived_at_final_stop', 'completed'
  final String customerStatusCode; // 'NOT_STARTED', 'EN_ROUTE_TO_STOP', 'WAITING_AT_STOP', 'TRIP_COMPLETED'
  final Map<String, dynamic>? currentStop;
  final Map<String, dynamic>? nextStop;
  final String? waitingStartedAt;
  final String? waitingUntil;
  final int waitingSecondsRemaining;
  final bool finalStopSkipped;
  final bool requiresOperationsReview;
  final int skippedStopsCount;

  // DP-1 additive fields
  final int? currentDetailId;
  final int? nextDetailId;
  final String? currentStopDepartedAt;
  final bool canDepart;
  final List<Map<String, dynamic>> departBlockers;
  final int waitWindowSecondsRemaining;
  final String lifecycleMode; // 'legacy' | 'explicit_departure'
  final PendingSkipRequestSummary? pendingSkipRequest;
  final SkipRequestDecision? lastSkipRequestDecision;

  // DP-2 WP6 additive deadline & cancellation fields
  final int? movementWindowMinutes;
  final String? movementOpensAt;
  final String? normalStartUntil;
  final String? lateStartRequestOpensAt;
  final String? lateStartRequestClosesAt;
  final bool? canRequestLateStart;
  final String? autoCancelAt;
  final int autoCancelExtensionMinutes;
  final bool lateStartApprovedNotStarted;
  final String? cancellationCause;
  final String? cancellationReason;

  Map<String, dynamic>? get current_stop => currentStop;
  bool get isExplicitDeparture => lifecycleMode == 'explicit_departure';
  bool get isCancelled => tripPhase == 'cancelled';
  bool get hasServerDeadlineFields =>
      movementOpensAt != null ||
      lateStartRequestOpensAt != null ||
      lateStartRequestClosesAt != null;
  bool get isFinalStopSkippedReview =>
      finalStopSkipped ||
      tripPhase == 'final_stop_skipped_requires_operations_review' ||
      customerStatusCode == 'FINAL_STOP_SKIPPED_REQUIRES_OPERATIONS_REVIEW';

  TripLifecycle({
    this.scheduledStartTime,
    this.canStartNow = false,
    this.requiresLateStartApproval = false,
    this.lateStartRequestStatus = 'none',
    this.lateStartApproved = false,
    this.movementStartedAt,
    this.firstStopArrivalDeadline,
    this.firstStopSecondsRemaining = 0,
    this.stationWaitMinutes = 1,
    this.arrivalRadiusMeters = 200.0,
    this.tripPhase = 'not_started',
    this.customerStatusCode = 'NOT_STARTED',
    this.currentStop,
    this.nextStop,
    this.waitingStartedAt,
    this.waitingUntil,
    this.waitingSecondsRemaining = 0,
    this.finalStopSkipped = false,
    this.requiresOperationsReview = false,
    this.skippedStopsCount = 0,
    this.currentDetailId,
    this.nextDetailId,
    this.currentStopDepartedAt,
    this.canDepart = false,
    this.departBlockers = const [],
    this.waitWindowSecondsRemaining = 0,
    this.lifecycleMode = 'legacy',
    this.pendingSkipRequest,
    this.lastSkipRequestDecision,
    this.movementWindowMinutes,
    this.movementOpensAt,
    this.normalStartUntil,
    this.lateStartRequestOpensAt,
    this.lateStartRequestClosesAt,
    this.canRequestLateStart,
    this.autoCancelAt,
    this.autoCancelExtensionMinutes = 0,
    this.lateStartApprovedNotStarted = false,
    this.cancellationCause,
    this.cancellationReason,
  });

  static int? _parseNullableInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    return int.tryParse(v.toString());
  }

  factory TripLifecycle.fromJson(Map<String, dynamic> json) {
    final rawBlockers = json['depart_blockers'];
    final parsedBlockers = <Map<String, dynamic>>[];
    if (rawBlockers is List) {
      for (final item in rawBlockers) {
        if (item is Map) {
          parsedBlockers.add(Map<String, dynamic>.from(item));
        }
      }
    }

    final rawPendingSkip = json['pending_skip_request'];
    final rawLastDecision = json['last_skip_request_decision'];

    return TripLifecycle(
      scheduledStartTime: json['scheduled_start_time']?.toString(),
      canStartNow: json['can_start_now'] == true || json['can_start_now'] == 1,
      requiresLateStartApproval: json['requires_late_start_approval'] == true || json['requires_late_start_approval'] == 1,
      lateStartRequestStatus: json['late_start_request_status']?.toString() ?? 'none',
      lateStartApproved: json['late_start_approved'] == true || json['late_start_approved'] == 1,
      movementStartedAt: json['movement_started_at']?.toString(),
      firstStopArrivalDeadline: json['first_stop_arrival_deadline']?.toString(),
      firstStopSecondsRemaining: int.tryParse(json['first_stop_seconds_remaining']?.toString() ?? '0') ?? 0,
      stationWaitMinutes: int.tryParse(json['station_wait_minutes']?.toString() ?? '1') ?? 1,
      arrivalRadiusMeters: double.tryParse(json['arrival_radius_meters']?.toString() ?? '200') ?? 200.0,
      tripPhase: json['trip_phase']?.toString() ?? 'not_started',
      customerStatusCode: json['customer_status_code']?.toString() ?? 'NOT_STARTED',
      currentStop: json['current_stop'] is Map ? Map<String, dynamic>.from(json['current_stop']) : null,
      nextStop: json['next_stop'] is Map ? Map<String, dynamic>.from(json['next_stop']) : null,
      waitingStartedAt: json['waiting_started_at']?.toString(),
      waitingUntil: json['waiting_until']?.toString(),
      waitingSecondsRemaining: int.tryParse(json['waiting_seconds_remaining']?.toString() ?? '0') ?? 0,
      finalStopSkipped: json['final_stop_skipped'] == true || json['final_stop_skipped'] == 1,
      requiresOperationsReview: json['requires_operations_review'] == true || json['requires_operations_review'] == 1,
      skippedStopsCount: int.tryParse(json['skipped_stops_count']?.toString() ?? '0') ?? 0,
      currentDetailId: _parseNullableInt(json['current_detail_id']),
      nextDetailId: _parseNullableInt(json['next_detail_id']),
      currentStopDepartedAt: json['current_stop_departed_at']?.toString(),
      canDepart: json['can_depart'] == true || json['can_depart'] == 1,
      departBlockers: parsedBlockers,
      waitWindowSecondsRemaining: int.tryParse(
            (json['wait_window_seconds_remaining'] ?? json['waiting_seconds_remaining'])?.toString() ?? '0',
          ) ??
          0,
      lifecycleMode: json['lifecycle_mode']?.toString() ?? 'legacy',
      pendingSkipRequest: rawPendingSkip is Map
          ? PendingSkipRequestSummary.fromJson(Map<String, dynamic>.from(rawPendingSkip))
          : null,
      lastSkipRequestDecision: rawLastDecision is Map
          ? SkipRequestDecision.fromJson(Map<String, dynamic>.from(rawLastDecision))
          : null,
      movementWindowMinutes: _parseNullableInt(json['movement_window_minutes']),
      movementOpensAt: json['movement_opens_at']?.toString(),
      normalStartUntil: json['normal_start_until']?.toString(),
      lateStartRequestOpensAt: json['late_start_request_opens_at']?.toString(),
      lateStartRequestClosesAt: json['late_start_request_closes_at']?.toString(),
      canRequestLateStart: json.containsKey('can_request_late_start')
          ? (json['can_request_late_start'] == true || json['can_request_late_start'] == 1)
          : null,
      autoCancelAt: json['auto_cancel_at']?.toString(),
      autoCancelExtensionMinutes: int.tryParse(json['auto_cancel_extension_minutes']?.toString() ?? '0') ?? 0,
      lateStartApprovedNotStarted: json['late_start_approved_not_started'] == true || json['late_start_approved_not_started'] == 1,
      cancellationCause: json['cancellation_cause']?.toString(),
      cancellationReason: json['cancellation_reason']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'scheduled_start_time': scheduledStartTime,
      'can_start_now': canStartNow,
      'requires_late_start_approval': requiresLateStartApproval,
      'late_start_request_status': lateStartRequestStatus,
      'late_start_approved': lateStartApproved,
      'movement_started_at': movementStartedAt,
      'first_stop_arrival_deadline': firstStopArrivalDeadline,
      'first_stop_seconds_remaining': firstStopSecondsRemaining,
      'station_wait_minutes': stationWaitMinutes,
      'arrival_radius_meters': arrivalRadiusMeters,
      'trip_phase': tripPhase,
      'customer_status_code': customerStatusCode,
      'current_stop': currentStop,
      'next_stop': nextStop,
      'waiting_started_at': waitingStartedAt,
      'waiting_until': waitingUntil,
      'waiting_seconds_remaining': waitingSecondsRemaining,
      'final_stop_skipped': finalStopSkipped,
      'requires_operations_review': requiresOperationsReview,
      'skipped_stops_count': skippedStopsCount,
      'current_detail_id': currentDetailId,
      'next_detail_id': nextDetailId,
      'current_stop_departed_at': currentStopDepartedAt,
      'can_depart': canDepart,
      'depart_blockers': departBlockers,
      'wait_window_seconds_remaining': waitWindowSecondsRemaining,
      'lifecycle_mode': lifecycleMode,
      'pending_skip_request': pendingSkipRequest?.toJson(),
      'last_skip_request_decision': lastSkipRequestDecision?.toJson(),
      'movement_window_minutes': movementWindowMinutes,
      'movement_opens_at': movementOpensAt,
      'normal_start_until': normalStartUntil,
      'late_start_request_opens_at': lateStartRequestOpensAt,
      'late_start_request_closes_at': lateStartRequestClosesAt,
      'can_request_late_start': canRequestLateStart,
      'auto_cancel_at': autoCancelAt,
      'auto_cancel_extension_minutes': autoCancelExtensionMinutes,
      'late_start_approved_not_started': lateStartApprovedNotStarted,
      'cancellation_cause': cancellationCause,
      'cancellation_reason': cancellationReason,
    };
  }
}
