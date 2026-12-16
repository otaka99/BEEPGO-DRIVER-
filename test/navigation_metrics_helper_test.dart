import 'package:flutter_test/flutter_test.dart';
import 'package:beepgo_driver/utils/navigation_metrics_helper.dart';

void main() {
  group('D-04 Distance to stop formatting and arrival radius', () {
    test('treats exact 0 meters as valid and formats as "0 م", not "--"', () {
      expect(
        NavigationMetricsHelper.formatDistanceDisplay(
          gpsDistanceMeters: 0.0,
          sdkDistanceMeters: null,
          hasPosition: true,
        ),
        '0 م',
      );
      expect(
        NavigationMetricsHelper.isWithinArrivalRadius(
          gpsDistanceMeters: 0.0,
          radiusMeters: 100.0,
        ),
        isTrue,
      );
    });

    test('uses direct GPS distance over SDK distance and keeps arrival GPS-authoritative', () {
      expect(
        NavigationMetricsHelper.formatDistanceDisplay(
          gpsDistanceMeters: 150.0,
          sdkDistanceMeters: 40.0,
          hasPosition: true,
        ),
        '150 م',
      );
      expect(
        NavigationMetricsHelper.isWithinArrivalRadius(
          gpsDistanceMeters: 150.0,
          radiusMeters: 100.0,
        ),
        isFalse,
      );
    });

    test('uses SDK distance for display only when GPS is unavailable without unlocking arrival', () {
      expect(
        NavigationMetricsHelper.formatDistanceDisplay(
          gpsDistanceMeters: null,
          sdkDistanceMeters: 1200.0,
          hasPosition: false,
        ),
        '1.2 كم',
      );
      expect(
        NavigationMetricsHelper.isWithinArrivalRadius(
          gpsDistanceMeters: null,
          radiusMeters: 100.0,
        ),
        isFalse,
      );
    });

    test('shows awaiting fix when neither position nor SDK distance exists', () {
      expect(
        NavigationMetricsHelper.formatDistanceDisplay(
          gpsDistanceMeters: null,
          sdkDistanceMeters: null,
          hasPosition: false,
        ),
        'جاري تحديد الموقع',
      );
      expect(
        NavigationMetricsHelper.formatDistanceDisplay(
          gpsDistanceMeters: null,
          sdkDistanceMeters: null,
          hasPosition: true,
        ),
        '--',
      );
    });
  });

  group('D-21 Driving ETA calculation', () {
    test('uses Navigation SDK timeToNextDestinationSeconds when > 0', () {
      final eta = NavigationMetricsHelper.computeDrivingEtaMinutes(
        sdkRemainingDurationSeconds: 840.0, // 14 mins
      );
      expect(eta, 14);
      expect(NavigationMetricsHelper.formatEtaDisplay(eta), '14 د');
    });

    test('returns null and "--" when SDK ETA is unavailable (even if GPS distance exists)', () {
      final etaNull = NavigationMetricsHelper.computeDrivingEtaMinutes(
        sdkRemainingDurationSeconds: null,
      );
      expect(etaNull, isNull);
      expect(NavigationMetricsHelper.formatEtaDisplay(etaNull), '--');

      final etaZero = NavigationMetricsHelper.computeDrivingEtaMinutes(
        sdkRemainingDurationSeconds: 0.0,
      );
      expect(etaZero, isNull);
      expect(NavigationMetricsHelper.formatEtaDisplay(etaZero), '--');

      final etaNegative = NavigationMetricsHelper.computeDrivingEtaMinutes(
        sdkRemainingDurationSeconds: -10.0,
      );
      expect(etaNegative, isNull);
      expect(NavigationMetricsHelper.formatEtaDisplay(etaNegative), '--');
    });
  });
}
