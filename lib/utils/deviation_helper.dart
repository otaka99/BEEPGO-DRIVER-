import 'dart:math';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class DeviationHelper {
  static const double offRouteThresholdMeters = 150.0;
  static const int offRouteRequiredSamples = 6;
  static const double maxAcceptedGpsAccuracy = 50.0;

  /// Calculates the shortest distance in meters from a given GPS point to a Polyline path.
  static double distanceToPolyline(LatLng point, List<LatLng> path) {
    if (path.isEmpty) return double.infinity;
    if (path.length == 1) return distanceInMeters(point, path.first);

    double minDistance = double.infinity;
    for (int i = 0; i < path.length - 1; i++) {
      final p1 = path[i];
      final p2 = path[i + 1];
      final dist = distanceToSegmentMeters(point, p1, p2);
      if (dist < minDistance) {
        minDistance = dist;
      }
    }
    return minDistance;
  }

  /// Calculates distance in meters between point P and line segment AB
  static double distanceToSegmentMeters(LatLng p, LatLng a, LatLng b) {
    final double l2 = _distanceSquared(a, b);
    if (l2 == 0) return distanceInMeters(p, a);

    // Project point P onto segment AB
    final double t = max(0.0, min(1.0, ((p.latitude - a.latitude) * (b.latitude - a.latitude) + (p.longitude - a.longitude) * (b.longitude - a.longitude)) / l2));
    final LatLng projection = LatLng(
      a.latitude + t * (b.latitude - a.latitude),
      a.longitude + t * (b.longitude - a.longitude),
    );

    return distanceInMeters(p, projection);
  }

  static double _distanceSquared(LatLng p1, LatLng p2) {
    final dx = p1.latitude - p2.latitude;
    final dy = p1.longitude - p2.longitude;
    return dx * dx + dy * dy;
  }

  /// Haversine formula to compute distance in meters between two LatLng coordinates
  static double distanceInMeters(LatLng p1, LatLng p2) {
    const double R = 6371000; // Earth radius in meters
    final dLat = _toRadians(p2.latitude - p1.latitude);
    final dLng = _toRadians(p2.longitude - p1.longitude);

    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(p1.latitude)) * cos(_toRadians(p2.latitude)) * sin(dLng / 2) * sin(dLng / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return R * c;
  }

  static double _toRadians(double degree) {
    return degree * pi / 180.0;
  }

  /// Finds the closest point ahead on the official polyline to guide captain back onto route.
  static LatLng? findRejoinPointAhead(LatLng currentPos, List<LatLng> officialPath, {double lookAheadMeters = 150.0}) {
    if (officialPath.isEmpty) return null;

    int closestIndex = 0;
    double minDistance = double.infinity;

    for (int i = 0; i < officialPath.length; i++) {
      final d = distanceInMeters(currentPos, officialPath[i]);
      if (d < minDistance) {
        minDistance = d;
        closestIndex = i;
      }
    }

    // Look ahead from closestIndex
    double accumulated = 0.0;
    for (int i = closestIndex; i < officialPath.length - 1; i++) {
      final segDist = distanceInMeters(officialPath[i], officialPath[i + 1]);
      accumulated += segDist;
      if (accumulated >= lookAheadMeters) {
        return officialPath[i + 1];
      }
    }

    return officialPath.last;
  }
}
