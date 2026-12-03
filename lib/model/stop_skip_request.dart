class StopSkipRequest {
  final int id;
  final int? plannedTripId;
  final int? plannedTripDetailId;
  final int? stopId;
  final String? stopName;
  final String status;
  final String? reasonCode;
  final String? reasonText;
  final String? reviewNote;
  final String? requestedAt;
  final String? reviewedAt;
  final String? escalatedAt;
  final String? driverAcknowledgedAt;
  final bool isFinalStop;
  final String? clientRequestId;

  const StopSkipRequest({
    required this.id,
    this.plannedTripId,
    this.plannedTripDetailId,
    this.stopId,
    this.stopName,
    required this.status,
    this.reasonCode,
    this.reasonText,
    this.reviewNote,
    this.requestedAt,
    this.reviewedAt,
    this.escalatedAt,
    this.driverAcknowledgedAt,
    this.isFinalStop = false,
    this.clientRequestId,
  });

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';
  bool get isWithdrawn => status == 'withdrawn';
  bool get isSuperseded => status == 'superseded';
  bool get isExpired => status == 'expired';
  bool get isDecided => isApproved || isRejected;
  bool get isUnacknowledged =>
      driverAcknowledgedAt == null || driverAcknowledgedAt!.trim().isEmpty;

  factory StopSkipRequest.fromJson(Map<String, dynamic> json) {
    int? parseInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      return int.tryParse(v.toString());
    }

    bool parseBool(dynamic v) {
      return v == true || v == 1 || v == '1' || v == 'true';
    }

    return StopSkipRequest(
      id: parseInt(json['id']) ?? 0,
      plannedTripId: parseInt(json['planned_trip_id']),
      plannedTripDetailId: parseInt(json['planned_trip_detail_id']),
      stopId: parseInt(json['stop_id']),
      stopName: json['stop_name']?.toString(),
      status: (json['status'] ?? 'pending').toString(),
      reasonCode: json['reason_code']?.toString(),
      reasonText: json['reason_text']?.toString(),
      reviewNote: json['review_note']?.toString(),
      requestedAt: json['requested_at']?.toString(),
      reviewedAt: json['reviewed_at']?.toString(),
      escalatedAt: json['escalated_at']?.toString(),
      driverAcknowledgedAt: json['driver_acknowledged_at']?.toString(),
      isFinalStop: parseBool(json['is_final_stop']),
      clientRequestId: json['client_request_id']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'planned_trip_id': plannedTripId,
      'planned_trip_detail_id': plannedTripDetailId,
      'stop_id': stopId,
      'stop_name': stopName,
      'status': status,
      'reason_code': reasonCode,
      'reason_text': reasonText,
      'review_note': reviewNote,
      'requested_at': requestedAt,
      'reviewed_at': reviewedAt,
      'escalated_at': escalatedAt,
      'driver_acknowledged_at': driverAcknowledgedAt,
      'is_final_stop': isFinalStop,
      'client_request_id': clientRequestId,
    };
  }
}

class PendingSkipRequestSummary {
  final int id;
  final int? plannedTripDetailId;
  final int? stopId;
  final String? stopName;
  final String status;
  final String? reasonCode;
  final String? reasonText;
  final String? requestedAt;
  final String? escalatedAt;
  final bool isFinalStop;

  const PendingSkipRequestSummary({
    required this.id,
    this.plannedTripDetailId,
    this.stopId,
    this.stopName,
    this.status = 'pending',
    this.reasonCode,
    this.reasonText,
    this.requestedAt,
    this.escalatedAt,
    this.isFinalStop = false,
  });

  factory PendingSkipRequestSummary.fromJson(Map<String, dynamic> json) {
    int? parseInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      return int.tryParse(v.toString());
    }

    return PendingSkipRequestSummary(
      id: parseInt(json['id']) ?? 0,
      plannedTripDetailId: parseInt(json['planned_trip_detail_id']),
      stopId: parseInt(json['stop_id']),
      stopName: json['stop_name']?.toString(),
      status: (json['status'] ?? 'pending').toString(),
      reasonCode: json['reason_code']?.toString(),
      reasonText: json['reason_text']?.toString(),
      requestedAt: json['requested_at']?.toString(),
      escalatedAt: json['escalated_at']?.toString(),
      isFinalStop: json['is_final_stop'] == true || json['is_final_stop'] == 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'planned_trip_detail_id': plannedTripDetailId,
      'stop_id': stopId,
      'stop_name': stopName,
      'status': status,
      'reason_code': reasonCode,
      'reason_text': reasonText,
      'requested_at': requestedAt,
      'escalated_at': escalatedAt,
      'is_final_stop': isFinalStop,
    };
  }
}

class SkipRequestDecision {
  final int id;
  final int? plannedTripDetailId;
  final int? stopId;
  final String? stopName;
  final String status;
  final String? reviewNote;
  final String? reviewedAt;
  final String? driverAcknowledgedAt;
  final bool isFinalStop;

  const SkipRequestDecision({
    required this.id,
    this.plannedTripDetailId,
    this.stopId,
    this.stopName,
    required this.status,
    this.reviewNote,
    this.reviewedAt,
    this.driverAcknowledgedAt,
    this.isFinalStop = false,
  });

  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';
  bool get isUnacknowledged =>
      driverAcknowledgedAt == null || driverAcknowledgedAt!.trim().isEmpty;

  factory SkipRequestDecision.fromJson(Map<String, dynamic> json) {
    int? parseInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      return int.tryParse(v.toString());
    }

    return SkipRequestDecision(
      id: parseInt(json['id']) ?? 0,
      plannedTripDetailId: parseInt(json['planned_trip_detail_id']),
      stopId: parseInt(json['stop_id']),
      stopName: json['stop_name']?.toString(),
      status: (json['status'] ?? '').toString(),
      reviewNote: json['review_note']?.toString(),
      reviewedAt: json['reviewed_at']?.toString(),
      driverAcknowledgedAt: json['driver_acknowledged_at']?.toString(),
      isFinalStop: json['is_final_stop'] == true || json['is_final_stop'] == 1,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'planned_trip_detail_id': plannedTripDetailId,
      'stop_id': stopId,
      'stop_name': stopName,
      'status': status,
      'review_note': reviewNote,
      'reviewed_at': reviewedAt,
      'driver_acknowledged_at': driverAcknowledgedAt,
      'is_final_stop': isFinalStop,
    };
  }
}
