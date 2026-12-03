import 'package:beepgo_driver/model/stop.dart';
import 'package:beepgo_driver/model/stop_skip_request.dart';

class TripDetails {
  int? id;
  int? stopId;
  int? tripId;
  int? sequence;
  String? plannedTimeStamp;
  String? actualTimestamp;
  String? arrivedAt;
  String? departedAt;
  int? interTime;
  Stop? stop;
  bool isSkipped;
  String? skippedAt;
  String? skipReasonCode;
  String? skipReasonText;
  StopSkipRequest? skipRequest;

  TripDetails({
    this.id,
    this.stopId,
    this.tripId,
    this.sequence,
    this.plannedTimeStamp,
    this.actualTimestamp,
    this.arrivedAt,
    this.departedAt,
    this.interTime,
    this.stop,
    this.isSkipped = false,
    this.skippedAt,
    this.skipReasonCode,
    this.skipReasonText,
    this.skipRequest,
  });

  String? get actualTimeStamp => actualTimestamp;
  bool get isArrived =>
      (arrivedAt != null && arrivedAt!.trim().isNotEmpty) ||
      (actualTimestamp != null && actualTimestamp!.trim().isNotEmpty);
  bool get isDeparted => departedAt != null && departedAt!.trim().isNotEmpty;
  bool get isCompleted => isDeparted || isSkipped;
  bool get isResolved => isDeparted || isArrived || isSkipped;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'stop_id': stopId,
      'trip_id': tripId,
      'sequence': sequence,
      'planned_timestamp': plannedTimeStamp,
      'actual_timestamp': actualTimestamp,
      'arrived_at': arrivedAt,
      'departed_at': departedAt,
      'inter_time': interTime,
      'stop': stop?.toJson(),
      'is_skipped': isSkipped,
      'skipped_at': skippedAt,
      'skip_reason_code': skipReasonCode,
      'skip_reason_text': skipReasonText,
      'skip_request': skipRequest?.toJson(),
    };
  }

  factory TripDetails.fromJson(json) {
    final nestedSkip = json['stop_skip'] is Map
        ? Map<String, dynamic>.from(json['stop_skip'])
        : null;
    final rawSkippedAt =
        json['skipped_at']?.toString() ?? nestedSkip?['skipped_at']?.toString();
    final rawIsSkipped = json['is_skipped'] == true ||
        json['is_skipped'] == 1 ||
        nestedSkip != null ||
        (rawSkippedAt != null && rawSkippedAt.trim().isNotEmpty);

    int? parseInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      return int.tryParse(v.toString());
    }

    final rawSkipReq = json['skip_request'];

    return TripDetails(
      id: parseInt(json['id']),
      stopId: parseInt(json['stop_id']),
      tripId: parseInt(json['trip_id']),
      sequence: parseInt(json['sequence']),
      plannedTimeStamp: json['planned_timestamp']?.toString(),
      actualTimestamp: json['actual_timestamp']?.toString(),
      arrivedAt: json['arrived_at']?.toString(),
      departedAt: json['departed_at']?.toString(),
      interTime: parseInt(json['inter_time']),
      stop: json['stop'] != null ? Stop.fromJson(json['stop']) : null,
      isSkipped: rawIsSkipped,
      skippedAt: rawSkippedAt,
      skipReasonCode: json['skip_reason_code']?.toString() ??
          nestedSkip?['reason_code']?.toString(),
      skipReasonText: json['skip_reason_text']?.toString() ??
          nestedSkip?['reason_text']?.toString(),
      skipRequest: rawSkipReq is Map
          ? StopSkipRequest.fromJson(Map<String, dynamic>.from(rawSkipReq))
          : null,
    );
  }
}
