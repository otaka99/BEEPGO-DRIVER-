import 'package:beepgo_driver/model/route_info.dart';
import 'package:beepgo_driver/model/trip_details.dart';
import 'package:beepgo_driver/model/passenger_by_stop.dart';
import 'package:beepgo_driver/model/trip_emergency_request.dart';
import 'package:beepgo_driver/model/official_route.dart';

import 'package:beepgo_driver/model/trip_lifecycle.dart';

class Trip {
  Trip({
    this.id,
    this.channel,
    this.routeId,
    this.plannedDate,
    this.route,
    this.reservedSeats,
    this.tripDetail,
    this.plannedTripDetail,
    this.passengersByStop,
    this.startedAt,
    this.endedAt,
    this.movementStartedAt,
    this.firstStopArrivalDeadline,
    this.bus,
    this.rawVehicleType,
    this.rawPlateNumber,
    this.rawBusNumber,
    this.busId,
    this.status,
    this.deletedAt,
    this.isDeleted,
    this.trashed,
    this.archived,
    this.cancelled,
    this.emergencyRequest,
    this.officialRoutePath,
    this.officialRouteSegments,
    this.lifecycle,
    this.scheduleRiskStatus,
    this.scheduleRiskReason,
    this.driverFare,
    this.driverId,
  });

  int? id;
  int? driverId;
  String? channel;
  int? routeId;
  String? plannedDate;
  DateTime? startedAt;
  DateTime? endedAt;
  DateTime? movementStartedAt;
  DateTime? firstStopArrivalDeadline;

  RouteInfo? route;
  int? reservedSeats;
  List<dynamic>? tripDetail, plannedTripDetail;
  List<PassengerByStop>? passengersByStop;
  List<OfficialRoutePoint>? officialRoutePath;
  List<OfficialRouteSegment>? officialRouteSegments;
  TripLifecycle? lifecycle;

  // Real assigned bus/vehicle data
  Map<String, dynamic>? bus;
  String? rawVehicleType;
  String? rawPlateNumber;
  String? rawBusNumber;
  int? busId;

  String? status;
  String? deletedAt;
  bool? isDeleted;
  bool? trashed;
  bool? archived;
  bool? cancelled;
  TripEmergencyRequest? emergencyRequest;
  String? scheduleRiskStatus;
  String? scheduleRiskReason;
  double? driverFare;

  String get vehicleType {
    if (bus != null) {
      if (bus!['vehicle_type'] != null && bus!['vehicle_type'] is Map) {
        final vt = bus!['vehicle_type'] as Map;
        final name = vt['name_ar'] ?? vt['name_en'] ?? vt['name'];
        if (name != null && name.toString().isNotEmpty) {
          return name.toString();
        }
      }
      final val = bus!['vehicle_type'] ??
          bus!['vehicle_type_name'] ??
          bus!['type'] ??
          bus!['car_type'] ??
          bus!['bus_type'] ??
          bus!['model'] ??
          bus!['name'] ??
          bus!['brand'];
      if (val != null && val.toString().isNotEmpty) return val.toString();
    }
    if (rawVehicleType != null && rawVehicleType!.isNotEmpty) {
      return rawVehicleType!;
    }
    return "مركبة";
  }

  String get plateNumber {
    if (bus != null) {
      final val = bus!['license'] ?? bus!['plate_number'] ?? bus!['plate'] ?? bus!['license_plate'];
      if (val != null) return val.toString();
    }
    if (rawPlateNumber != null && rawPlateNumber!.isNotEmpty) {
      return rawPlateNumber!;
    }
    return "--";
  }

  String get busNumber {
    if (bus != null) {
      final val = bus!['bus_number'] ?? bus!['vehicle_number'] ?? bus!['code'] ?? bus!['bus_no'] ?? bus!['id'];
      if (val != null) return val.toString();
    }
    if (rawBusNumber != null && rawBusNumber!.isNotEmpty) {
      return rawBusNumber!;
    }
    return "--";
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'channel': channel,
      'route_id': routeId,
      'planned_date': plannedDate,
      'route': route,
      'reserved_seats': reservedSeats,
      'trip_detail': tripDetail,
      'planned_trip_detail': plannedTripDetail,
      'passengers_by_stop': passengersByStop?.map((p) => p.toJson()).toList(),
      'started_at': startedAt?.toIso8601String() ?? '',
      'ended_at': endedAt?.toIso8601String() ?? '',
      'bus': bus,
      'vehicle_type': rawVehicleType,
      'plate_number': rawPlateNumber,
      'bus_number': rawBusNumber,
      'bus_id': busId,
      'status': status,
      'deleted_at': deletedAt,
      'is_deleted': isDeleted,
      'trashed': trashed,
      'archived': archived,
      'cancelled': cancelled,
      'schedule_risk_status': scheduleRiskStatus,
      'schedule_risk_reason': scheduleRiskReason,
      'driver_fare': driverFare,
      'driver_id': driverId,
    };
  }

  static Trip fromJson(json) {
    return Trip(
      id: json['id'],
      driverId: json['driver_id'] != null
          ? int.tryParse(json['driver_id'].toString())
          : null,
      channel: json['channel'],
      routeId: json['route_id'],
      plannedDate: json['planned_date'],
      route: json['route'] != null ? RouteInfo.fromJson(json['route']) : null,
      reservedSeats: json['reserved_seats'],
      tripDetail: json['trip_detail'] != null ? json['trip_detail'].map((p) => TripDetails.fromJson(p)).toList() : null,
      plannedTripDetail: json['planned_trip_detail'] != null ? json['planned_trip_detail'].map((p) => TripDetails.fromJson(p)).toList() : null,
      passengersByStop: json['passengers_by_stop'] != null && json['passengers_by_stop'] is List
          ? (json['passengers_by_stop'] as List).map((p) => PassengerByStop.fromJson(p)).toList()
          : null,
      startedAt: json['started_at'] != null && json['started_at'].toString().isNotEmpty ? DateTime.tryParse(json['started_at'].toString()) : null,
      endedAt: json['ended_at'] != null && json['ended_at'].toString().isNotEmpty ? DateTime.tryParse(json['ended_at'].toString()) : null,
      movementStartedAt: json['movement_started_at'] != null && json['movement_started_at'].toString().isNotEmpty ? DateTime.tryParse(json['movement_started_at'].toString()) : null,
      firstStopArrivalDeadline: json['first_stop_arrival_deadline'] != null && json['first_stop_arrival_deadline'].toString().isNotEmpty ? DateTime.tryParse(json['first_stop_arrival_deadline'].toString()) : null,
      bus: json['bus'] != null && json['bus'] is Map ? Map<String, dynamic>.from(json['bus']) : (json['vehicle'] != null && json['vehicle'] is Map ? Map<String, dynamic>.from(json['vehicle']) : null),
      rawVehicleType: json['vehicle_type']?.toString() ?? json['vehicle_model']?.toString() ?? json['type']?.toString() ?? json['model']?.toString(),
      rawPlateNumber: json['license']?.toString() ?? json['plate_number']?.toString() ?? json['plate']?.toString() ?? json['license_plate']?.toString(),
      rawBusNumber: json['bus_number']?.toString() ?? json['vehicle_number']?.toString() ?? json['bus_no']?.toString(),
      busId: json['bus_id'] != null 
          ? int.tryParse(json['bus_id'].toString()) 
          : (json['vehicle_id'] != null 
              ? int.tryParse(json['vehicle_id'].toString()) 
              : (json['bus'] != null && json['bus'] is! Map
                  ? int.tryParse(json['bus'].toString())
                  : (json['vehicle'] != null && json['vehicle'] is! Map
                      ? int.tryParse(json['vehicle'].toString())
                      : null))),
      status: json['status']?.toString(),
      deletedAt: json['deleted_at']?.toString(),
      isDeleted: json['is_deleted'] == true || json['is_deleted'] == 1 || json['is_deleted'] == 'true',
      trashed: json['trashed'] == true || json['trashed'] == 1 || json['trashed'] == 'true',
      archived: json['archived'] == true || json['archived'] == 1 || json['archived'] == 'true',
      cancelled: json['cancelled'] == true || json['cancelled'] == 1 || json['cancelled'] == 'true' || json['status'] == 'cancelled' || json['status'] == 'deleted',
      emergencyRequest: json['emergency_request'] != null ? TripEmergencyRequest.fromJson(json['emergency_request']) : null,
      officialRoutePath: json['official_route_path'] != null && json['official_route_path'] is List
          ? (json['official_route_path'] as List).map((p) => OfficialRoutePoint.fromJson(p)).toList()
          : null,
      officialRouteSegments: json['official_route_segments'] != null && json['official_route_segments'] is List
          ? (json['official_route_segments'] as List).map((s) => OfficialRouteSegment.fromJson(s)).toList()
          : null,
      lifecycle: json['lifecycle'] != null && json['lifecycle'] is Map ? TripLifecycle.fromJson(Map<String, dynamic>.from(json['lifecycle'])) : null,
      scheduleRiskStatus: json['schedule_risk_status']?.toString() ?? json['schedule_risk']?.toString(),
      scheduleRiskReason: json['schedule_risk_reason']?.toString(),
      driverFare: json['driver_fare'] != null ? double.tryParse(json['driver_fare'].toString()) : null,
    );
  }
}