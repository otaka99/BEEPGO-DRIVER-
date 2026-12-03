class NavigationMetricsHelper {
  /// Arrival eligibility strictly depends on direct GPS distance, never SDK road distance.
  static bool isWithinArrivalRadius({
    required double? gpsDistanceMeters,
    required double radiusMeters,
  }) {
    if (gpsDistanceMeters == null || !gpsDistanceMeters.isFinite || gpsDistanceMeters < 0) {
      return false;
    }
    return gpsDistanceMeters <= radiusMeters;
  }

  /// Display distance prefers authoritative GPS distance, falling back to SDK road distance
  /// ONLY for UI presentation when GPS distance is temporarily unavailable.
  /// Zero meters (0m) is explicitly treated as a valid distance.
  static double? pickDisplayDistanceMeters({
    required double? gpsDistanceMeters,
    required double? sdkDistanceMeters,
  }) {
    if (gpsDistanceMeters != null && gpsDistanceMeters.isFinite && gpsDistanceMeters >= 0) {
      return gpsDistanceMeters;
    }
    if (sdkDistanceMeters != null && sdkDistanceMeters.isFinite && sdkDistanceMeters >= 0) {
      return sdkDistanceMeters;
    }
    return null;
  }

  /// Format remaining distance for UI display.
  /// Exact 0m renders as "0 م". Unavailable renders "جاري تحديد الموقع" when position is not yet fixed, or "--".
  static String formatDistanceDisplay({
    required double? gpsDistanceMeters,
    required double? sdkDistanceMeters,
    required bool hasPosition,
  }) {
    final distanceMeters = pickDisplayDistanceMeters(
      gpsDistanceMeters: gpsDistanceMeters,
      sdkDistanceMeters: sdkDistanceMeters,
    );

    if (distanceMeters == null) {
      return hasPosition ? "--" : "جاري تحديد الموقع";
    }

    if (distanceMeters >= 1000) {
      return "${(distanceMeters / 1000).toStringAsFixed(1)} كم";
    }
    return "${distanceMeters.toInt()} م";
  }

  /// Compute driving ETA in minutes (never fabricates ETA when SDK ETA is unavailable):
  /// 1. Use Navigation SDK remaining duration when valid and > 0.
  /// 2. Otherwise return null (unavailable / "--").
  static int? computeDrivingEtaMinutes({
    required double? sdkRemainingDurationSeconds,
  }) {
    if (sdkRemainingDurationSeconds != null &&
        sdkRemainingDurationSeconds.isFinite &&
        sdkRemainingDurationSeconds > 0) {
      return (sdkRemainingDurationSeconds / 60).ceil();
    }

    return null;
  }

  /// Format driving ETA for UI display. Returns "--" when ETA is null/unavailable.
  static String formatEtaDisplay(int? etaMinutes) {
    if (etaMinutes == null) {
      return "--";
    }
    return "$etaMinutes د";
  }
}
