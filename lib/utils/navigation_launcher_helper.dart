import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import '../model/trip.dart';
import '../model/trip_lifecycle.dart';
import 'stop_progression_helper.dart';

class NavigationLauncherHelper {
  /// Resolves the authoritative current/next target stop coordinates for a trip.
  /// Returns `null` when the trip has no valid uncompleted target stop (never falls back
  /// to `stops.first` or `stops.last`).
  static ({double lat, double lng, String stopName})? resolveNextStop(
    Trip trip, {
    TripLifecycle? lifecycleOverride,
    Set<int> completedStopIds = const {},
    int minAllowedDetailIndex = 0,
  }) {
    final target = StopProgressionHelper.resolveAuthoritativeTargetStop(
      trip,
      lifecycleOverride: lifecycleOverride,
      completedStopIds: completedStopIds,
      minAllowedDetailIndex: minAllowedDetailIndex,
    );
    if (target == null || target.lat == null || target.lng == null) {
      return null;
    }
    return (lat: target.lat!, lng: target.lng!, stopName: target.name);
  }

  /// Resolves the authoritative first stop of [trip] for pre-trip external navigation.
  /// Strictly inspects the first planned stop without fallback to later stops.
  /// Returns `null` if trip is cancelled/ended or first stop coordinates are missing/invalid.
  static ({double lat, double lng, String stopName})? resolvePreTripFirstStop(Trip trip) {
    if (trip.cancelled == true || trip.endedAt != null) {
      return null;
    }
    final details = trip.plannedTripDetail;
    if (details == null || details.isEmpty) {
      return null;
    }

    final firstStop = details.first.stop;
    if (firstStop == null) {
      return null;
    }

    final double? lat = double.tryParse(firstStop.lat?.toString() ?? '');
    final double? lng = double.tryParse(firstStop.lng?.toString() ?? '');
    if (lat == null || lng == null || lat.isNaN || lng.isNaN) {
      return null;
    }
    if ((lat == 0.0 && lng == 0.0) || lat.abs() > 90.0 || lng.abs() > 180.0) {
      return null;
    }

    final stopName = (firstStop.name != null && firstStop.name!.trim().isNotEmpty)
        ? firstStop.name!.trim()
        : 'نقطة البداية';

    return (lat: lat, lng: lng, stopName: stopName);
  }

  /// True only before trip movement starts and when authoritative first-stop coordinates exist.
  static bool canLaunchPreTripToFirstStop(Trip trip) {
    if (trip.startedAt != null || trip.movementStartedAt != null) {
      return false;
    }
    return resolvePreTripFirstStop(trip) != null;
  }

  /// Launches external navigation directly to the trip's starting stop before trip starts.
  /// Never triggers trip start or the embedded Navigation SDK.
  static Future<bool> launchPreTripToFirstStop(
    Trip trip, {
    Future<bool> Function(double lat, double lng, String? stopName)? launcher,
  }) async {
    if (!canLaunchPreTripToFirstStop(trip)) {
      return false;
    }
    final first = resolvePreTripFirstStop(trip);
    if (first == null) {
      return false;
    }
    final fn = launcher ??
        (double lat, double lng, String? stopName) => launchGoogleMapsNavigation(
              lat: lat,
              lng: lng,
              stopName: stopName,
            );
    return fn(first.lat, first.lng, first.stopName);
  }

  /// Launches Google Maps external navigation directly to a [ResolvedTargetStop].
  static Future<bool> launchForTargetStop(ResolvedTargetStop? target) async {
    if (target == null || target.lat == null || target.lng == null) {
      return false;
    }
    return launchGoogleMapsNavigation(
      lat: target.lat!,
      lng: target.lng!,
      stopName: target.name,
    );
  }

  /// Opens Google Maps external navigation targeting the specified stop coordinates.
  static Future<bool> launchGoogleMapsNavigation({
    required double lat,
    required double lng,
    String? stopName,
  }) async {
    // 1. Android turn-by-turn navigation intent
    final androidIntentUri = Uri.parse("google.navigation:q=$lat,$lng&mode=d");

    // 2. Standard Google Maps directions URL (works on Android, iOS, and Web browser)
    final webDirectionsUri = Uri.parse(
      "https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving",
    );

    try {
      if (await canLaunchUrl(androidIntentUri)) {
        return await launchUrl(
          androidIntentUri,
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (e) {
      debugPrint("[NavigationLauncher] Android intent failed, falling back: $e");
    }

    try {
      if (await canLaunchUrl(webDirectionsUri)) {
        return await launchUrl(
          webDirectionsUri,
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (e) {
      debugPrint("[NavigationLauncher] Web directions URL failed: $e");
    }

    return false;
  }

  /// Convenience method to resolve next stop and launch Google Maps navigation for a trip.
  static Future<bool> launchForTrip(
    Trip trip, {
    TripLifecycle? lifecycleOverride,
    Set<int> completedStopIds = const {},
    int minAllowedDetailIndex = 0,
  }) async {
    final next = resolveNextStop(
      trip,
      lifecycleOverride: lifecycleOverride,
      completedStopIds: completedStopIds,
      minAllowedDetailIndex: minAllowedDetailIndex,
    );
    if (next == null) return false;
    return launchGoogleMapsNavigation(
      lat: next.lat,
      lng: next.lng,
      stopName: next.stopName,
    );
  }
}
