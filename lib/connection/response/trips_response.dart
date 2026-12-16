import 'package:beepgo_driver/utils/log.dart';
import 'package:beepgo_driver/model/trip.dart';

class TripsResponse {
  List<Trip>? items = [];

  TripsResponse({this.items});

  factory TripsResponse.fromJson(List<dynamic> list) {
    if (list.isNotEmpty) {
      try {
        for (int i = 0; i < list.length && i < 3; i++) {
          final dynamic item = list[i];
          if (item is Map) {
            final id = item['id'];
            final tripId = item['trip_id'] ?? item['tripId'];
            final plannedDate = item['planned_date'] ?? item['date'] ?? item['plannedDate'];
            final startedAt = item['started_at'];
            final endedAt = item['ended_at'];
            final busId = item['bus_id'] ?? item['busId'];
            final driverId = item['driver_id'] ?? item['driverId'];
            final routeId = item['route_id'] ?? item['routeId'];
            
            final routeKeys = item['route'] is Map ? (item['route'] as Map).keys.toList() : null;
            final plannedTripDetailKeys = item['planned_trip_detail'] is List 
                ? (item['planned_trip_detail'] as List).isNotEmpty && item['planned_trip_detail'][0] is Map 
                    ? (item['planned_trip_detail'][0] as Map).keys.toList() 
                    : null 
                : null;
            final busKeys = item['bus'] is Map ? (item['bus'] as Map).keys.toList() : null;
            final busLicense = item['bus'] is Map ? (item['bus'] as Map)['license']?.toString() : null;
            
            // Look for any potential recurrence fields
            final effectiveDate = item['effective_date'] ?? item['effectiveDate'] ?? (item['route'] is Map ? (item['route'] as Map)['effective_date'] : null);
            final repeatedEveryDays = item['repeated_every_days'] ?? item['repeatedEveryDays'] ?? (item['route'] is Map ? (item['route'] as Map)['repeated_every_days'] : null);
            final arrivalTimeAtFirstStop = item['arrival_time_at_first_stop'] ?? (item['planned_trip_detail'] is List && (item['planned_trip_detail'] as List).isNotEmpty && item['planned_trip_detail'][0] is Map ? (item['planned_trip_detail'][0] as Map)['planned_timestamp'] : null);
            
            final anyTimeFieldFound = item['start_time'] ?? item['planned_time'] ?? item['time'];
            
            logDebug("[Assigned Trip Diagnostic] id=$id | trip_id=$tripId | planned_date=$plannedDate | started_at=$startedAt | ended_at=$endedAt | bus_id=$busId | driver_id=$driverId | route_id=$routeId | route_keys=$routeKeys | planned_trip_detail_keys=$plannedTripDetailKeys | bus_keys=$busKeys | bus_license=$busLicense | effective_date=$effectiveDate | repeated_every_days=$repeatedEveryDays | arrival_time_at_first_stop=$arrivalTimeAtFirstStop | any_time_field_found=$anyTimeFieldFound");
          }
        }
        
        // Print Bus License Source log for verification
        final firstItem = list.first;
        if (firstItem is Map) {
          final id = firstItem['id'];
          final busId = firstItem['bus_id'] ?? firstItem['busId'];
          final hasBus = firstItem['bus'] != null;
          
          String licenseSource = "none";
          String? licenseValue;
          if (firstItem['bus'] is Map && (firstItem['bus'] as Map)['license'] != null) {
            licenseSource = "bus.license";
            licenseValue = (firstItem['bus'] as Map)['license']?.toString();
          } else if (firstItem['bus'] is Map && (firstItem['bus'] as Map)['plate_number'] != null) {
            licenseSource = "bus.plate_number";
            licenseValue = (firstItem['bus'] as Map)['plate_number']?.toString();
          } else if (firstItem['license'] != null) {
            licenseSource = "trip.license";
            licenseValue = firstItem['license']?.toString();
          } else if (firstItem['plate_number'] != null) {
            licenseSource = "trip.plate_number";
            licenseValue = firstItem['plate_number']?.toString();
          }
          
          logDebug("[Bus License Source] tripId=$id | busId=$busId | hasBus=$hasBus | licenseSource=$licenseSource | licenseValue=$licenseValue");
        }
      } catch (e) {
        logDebug("[Assigned Trip Diagnostic Print Error] $e");
      }
    }
    return TripsResponse(
        items: list.map((p) => Trip.fromJson(p)).toList()
    );
  }
}