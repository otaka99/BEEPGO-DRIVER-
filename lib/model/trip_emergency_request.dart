class TripEmergencyRequest {
  int? id;
  int? plannedTripId;
  String? reason;
  String? note;
  String? status;
  DateTime? requestedAt;
  DateTime? reviewedAt;
  String? reviewNote;

  TripEmergencyRequest({
    this.id,
    this.plannedTripId,
    this.reason,
    this.note,
    this.status,
    this.requestedAt,
    this.reviewedAt,
    this.reviewNote,
  });

  factory TripEmergencyRequest.fromJson(dynamic json) {
    if (json == null || json is! Map) {
      return TripEmergencyRequest();
    }
    return TripEmergencyRequest(
      id: json['id'] != null ? int.tryParse(json['id'].toString()) : null,
      plannedTripId: json['planned_trip_id'] != null ? int.tryParse(json['planned_trip_id'].toString()) : null,
      reason: json['reason']?.toString(),
      note: json['note']?.toString(),
      status: json['status']?.toString(),
      requestedAt: json['requested_at'] != null ? DateTime.tryParse(json['requested_at'].toString()) : null,
      reviewedAt: json['reviewed_at'] != null ? DateTime.tryParse(json['reviewed_at'].toString()) : null,
      reviewNote: json['review_note']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'planned_trip_id': plannedTripId,
      'reason': reason,
      'note': note,
      'status': status,
      'requested_at': requestedAt?.toIso8601String(),
      'reviewed_at': reviewedAt?.toIso8601String(),
      'review_note': reviewNote,
    };
  }
}
