class OfficialRoutePoint {
  final double lat;
  final double lng;

  OfficialRoutePoint({
    required this.lat,
    required this.lng,
  });

  Map<String, dynamic> toJson() {
    return {
      'lat': lat,
      'lng': lng,
    };
  }

  factory OfficialRoutePoint.fromJson(dynamic json) {
    if (json == null || json is! Map) {
      return OfficialRoutePoint(lat: 0.0, lng: 0.0);
    }
    final latVal = double.tryParse(json['lat']?.toString() ?? '') ?? 0.0;
    final lngVal = double.tryParse(json['lng']?.toString() ?? '') ?? 0.0;
    return OfficialRoutePoint(lat: latVal, lng: lngVal);
  }
}

class OfficialRouteSegment {
  final int order;
  final int routeStopId;
  final int fromStopId;
  final int toStopId;
  final String summary;
  final List<OfficialRoutePoint> path;

  OfficialRouteSegment({
    required this.order,
    required this.routeStopId,
    required this.fromStopId,
    required this.toStopId,
    required this.summary,
    required this.path,
  });

  Map<String, dynamic> toJson() {
    return {
      'order': order,
      'route_stop_id': routeStopId,
      'from_stop_id': fromStopId,
      'to_stop_id': toStopId,
      'summary': summary,
      'path': path.map((p) => p.toJson()).toList(),
    };
  }

  factory OfficialRouteSegment.fromJson(dynamic json) {
    if (json == null || json is! Map) {
      return OfficialRouteSegment(
        order: 0,
        routeStopId: 0,
        fromStopId: 0,
        toStopId: 0,
        summary: '',
        path: [],
      );
    }

    final pathList = <OfficialRoutePoint>[];
    if (json['path'] != null && json['path'] is List) {
      for (var item in json['path']) {
        pathList.add(OfficialRoutePoint.fromJson(item));
      }
    }

    return OfficialRouteSegment(
      order: int.tryParse(json['order']?.toString() ?? '') ?? 0,
      routeStopId: int.tryParse(json['route_stop_id']?.toString() ?? '') ?? 0,
      fromStopId: int.tryParse(json['from_stop_id']?.toString() ?? '') ?? 0,
      toStopId: int.tryParse(json['to_stop_id']?.toString() ?? '') ?? 0,
      summary: json['summary']?.toString() ?? '',
      path: pathList,
    );
  }
}
