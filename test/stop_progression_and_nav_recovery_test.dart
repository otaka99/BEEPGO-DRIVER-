import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

import 'package:beepgo_driver/gui/widgets/navigation_recovery_banner.dart';
import 'package:beepgo_driver/model/stop.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/model/trip_details.dart';
import 'package:beepgo_driver/model/trip_lifecycle.dart';
import 'package:beepgo_driver/utils/camera_follow_coordinator.dart';
import 'package:beepgo_driver/utils/navigation_launcher_helper.dart';
import 'package:beepgo_driver/utils/navigation_metrics_helper.dart';
import 'package:beepgo_driver/utils/stop_progression_helper.dart';

Stop _makeStop(int id, String name, double lat, double lng) {
  return Stop(
    id: id,
    name: name,
    lat: lat.toString(),
    lng: lng.toString(),
  );
}

TripDetails _makeDetail({
  required int detailId,
  required Stop stop,
  String? plannedTimestamp,
  String? actualTimestamp,
}) {
  return TripDetails(
    id: detailId,
    stopId: stop.id,
    tripId: 100,
    plannedTimeStamp: plannedTimestamp ?? '10:00:00',
    actualTimestamp: actualTimestamp,
    stop: stop,
  );
}

Map<String, dynamic> _stopMap(Stop stop) {
  return {
    'id': stop.id,
    'name': stop.name,
    'lat': stop.lat,
    'lng': stop.lng,
  };
}

void main() {
  final stopA = _makeStop(10, 'المحطة أ', 30.0444, 31.2357);
  final stopB = _makeStop(20, 'المحطة ب', 30.0800, 31.2800);
  final stopC = _makeStop(30, 'المحطة ج', 30.1200, 31.3300);

  group('D-17 & D-19 StopProgressionHelper & Monotonicity', () {
    test('1. Resolves Stop B when Stop A is completed and Stop B is active', () {
      final trip = Trip(
        id: 100,
        plannedTripDetail: [
          _makeDetail(detailId: 1, stop: stopA, actualTimestamp: '2026-11-12 09:00:00'),
          _makeDetail(detailId: 2, stop: stopB),
          _makeDetail(detailId: 3, stop: stopC),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          currentStop: _stopMap(stopB),
          nextStop: _stopMap(stopC),
        ),
      );

      final tracker = StopProgressionTracker();
      final resolved = tracker.recordAndResolve(trip: trip);

      expect(resolved, isNotNull);
      expect(resolved!.stopId, 20);
      expect(resolved.name, 'المحطة ب');
      expect(resolved.detailIndex, 1);
      expect(tracker.completedStopIds, contains(10));
    });

    test('2 & 7. Rejects stale / out-of-order response pointing back to Stop A after Stop B is active', () {
      final tracker = StopProgressionTracker();

      final activeAtB = Trip(
        id: 100,
        plannedTripDetail: [
          _makeDetail(detailId: 1, stop: stopA, actualTimestamp: '2026-11-12 09:00:00'),
          _makeDetail(detailId: 2, stop: stopB),
          _makeDetail(detailId: 3, stop: stopC),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          currentStop: _stopMap(stopB),
          nextStop: _stopMap(stopC),
        ),
      );

      final firstTarget = tracker.recordAndResolve(trip: activeAtB, requestSequence: 2);
      expect(firstTarget?.stopId, 20);

      // Out-of-order older HTTP response arrives with sequence 1 and stale Stop A
      final staleStopA = Trip(
        id: 100,
        plannedTripDetail: [
          _makeDetail(detailId: 1, stop: stopA),
          _makeDetail(detailId: 2, stop: stopB),
          _makeDetail(detailId: 3, stop: stopC),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_to_first_stop',
          currentStop: _stopMap(stopA),
          nextStop: _stopMap(stopB),
        ),
      );

      expect(
        tracker.shouldAcceptUpdate(trip: staleStopA, requestSequence: 1),
        isFalse,
      );

      // Even if someone passes a newer request number with regressive stop data, rank check rejects it
      expect(
        tracker.shouldAcceptUpdate(trip: staleStopA, requestSequence: 3),
        isFalse,
      );

      // Resolving against tracked completed state still skips Stop A and yields Stop B
      final resolvedAfterStale = tracker.recordAndResolve(trip: staleStopA, requestSequence: 1);
      expect(resolvedAfterStale?.stopId, 20);
    });

    test('3. Returns null instead of falling back to stops.first when completed or no valid target', () {
      final completedTrip = Trip(
        id: 100,
        endedAt: DateTime(2026, 11, 12, 11, 0),
        plannedTripDetail: [
          _makeDetail(detailId: 1, stop: stopA, actualTimestamp: '2026-11-12 09:00:00'),
          _makeDetail(detailId: 2, stop: stopB, actualTimestamp: '2026-11-12 09:30:00'),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'completed',
          currentStop: null,
          nextStop: null,
        ),
      );

      expect(
        StopProgressionHelper.resolveAuthoritativeTargetStop(completedTrip),
        isNull,
      );

      final missingCoordsLifecycleTrip = Trip(
        id: 101,
        plannedTripDetail: [
          _makeDetail(detailId: 1, stop: stopA, actualTimestamp: '2026-11-12 09:00:00'),
          _makeDetail(
            detailId: 2,
            stop: Stop(id: 20, name: 'بدون إحداثيات', lat: null, lng: ''),
          ),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          currentStop: {'id': 20, 'name': 'بدون إحداثيات', 'lat': null, 'lng': ''},
        ),
      );

      expect(
        StopProgressionHelper.resolveAuthoritativeTargetStop(missingCoordsLifecycleTrip),
        isNull,
      );
    });

    test('4. Stop transition B -> C changes identity key once; repeated B -> B does not change key', () {
      final tracker = StopProgressionTracker();

      final atB1 = Trip(
        id: 100,
        plannedTripDetail: [
          _makeDetail(detailId: 1, stop: stopA, actualTimestamp: '09:00'),
          _makeDetail(detailId: 2, stop: stopB),
          _makeDetail(detailId: 3, stop: stopC),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          currentStop: _stopMap(stopB),
          nextStop: _stopMap(stopC),
        ),
      );
      final targetB1 = tracker.recordAndResolve(trip: atB1, requestSequence: 1)!;

      // Another poll still targeting B
      final atB2 = Trip(
        id: 100,
        plannedTripDetail: [
          _makeDetail(detailId: 1, stop: stopA, actualTimestamp: '09:00'),
          _makeDetail(detailId: 2, stop: stopB),
          _makeDetail(detailId: 3, stop: stopC),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'at_stop_waiting',
          waitingSecondsRemaining: 120,
          currentStop: _stopMap(stopB),
          nextStop: _stopMap(stopC),
        ),
      );
      final targetB2 = tracker.recordAndResolve(trip: atB2, requestSequence: 2)!;
      expect(targetB2.targetIdentityKey, equals(targetB1.targetIdentityKey));

      // Progression from B -> C
      final atC = Trip(
        id: 100,
        plannedTripDetail: [
          _makeDetail(detailId: 1, stop: stopA, actualTimestamp: '09:00'),
          _makeDetail(detailId: 2, stop: stopB, actualTimestamp: '09:30'),
          _makeDetail(detailId: 3, stop: stopC),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          currentStop: _stopMap(stopC),
          nextStop: null,
        ),
      );
      final targetC = tracker.recordAndResolve(trip: atC, requestSequence: 3)!;
      expect(targetC.stopId, 30);
      expect(targetC.targetIdentityKey, isNot(equals(targetB2.targetIdentityKey)));
    });
  });

  group('D-20 Confirm Arrival distance to current authoritative stop', () {
    test('5 & 6. Enables within radius of current target B and stays disabled near old completed A', () {
      final tripAtB = Trip(
        id: 100,
        plannedTripDetail: [
          _makeDetail(detailId: 1, stop: stopA, actualTimestamp: '09:00'),
          _makeDetail(detailId: 2, stop: stopB),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          arrivalRadiusMeters: 100.0,
          currentStop: _stopMap(stopB),
        ),
      );

      final target = StopProgressionHelper.resolveAuthoritativeTargetStop(
        tripAtB,
        completedStopIds: {10},
        minAllowedDetailIndex: 1,
      )!;

      // Driver stands right next to Stop B (~20m)
      final distWhenNearB = Geolocator.distanceBetween(
        30.0801,
        31.2801,
        target.lat!,
        target.lng!,
      );
      expect(
        NavigationMetricsHelper.isWithinArrivalRadius(
          gpsDistanceMeters: distWhenNearB,
          radiusMeters: 100.0,
        ),
        isTrue,
      );

      // Driver stands directly on old completed Stop A (0m from A, >5km from B)
      final distWhenNearCompletedA = Geolocator.distanceBetween(
        30.0444,
        31.2357,
        target.lat!,
        target.lng!,
      );
      expect(distWhenNearCompletedA, greaterThan(1000));
      expect(
        NavigationMetricsHelper.isWithinArrivalRadius(
          gpsDistanceMeters: distWhenNearCompletedA,
          radiusMeters: 100.0,
        ),
        isFalse,
      );
    });
  });

  group('D-22 CameraFollowCoordinator pan pause & auto-restore', () {
    test('8. Manual pan pauses auto-follow and restores after delay without further panning', () async {
      int restoreCalls = 0;
      final coordinator = CameraFollowCoordinator(
        autoRestoreDelay: const Duration(milliseconds: 60),
        onRestoreFollow: () {
          restoreCalls++;
        },
      );

      expect(coordinator.isFollowing, isTrue);

      coordinator.onUserPanStarted();
      expect(coordinator.isFollowing, isFalse);
      expect(coordinator.isPausedByUser, isTrue);
      expect(coordinator.hasPendingRestoreTimer, isTrue);

      // Still paused shortly before delay completes
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(restoreCalls, 0);
      expect(coordinator.isFollowing, isFalse);

      // Resumes automatically after inactivity timeout
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(restoreCalls, 1);
      expect(coordinator.isFollowing, isTrue);
      expect(coordinator.isPausedByUser, isFalse);

      // Explicit recenter cancels pending timer and restores immediately
      coordinator.onUserPanStarted();
      expect(coordinator.hasPendingRestoreTimer, isTrue);
      coordinator.recenterNow();
      expect(restoreCalls, 2);
      expect(coordinator.isFollowing, isTrue);
      expect(coordinator.hasPendingRestoreTimer, isFalse);

      coordinator.dispose();
    });
  });

  group('D-35 NavigationRecoveryBanner & External Maps Target', () {
    testWidgets('9. Displays visible failure message and wires Retry & Open Google Maps actions', (tester) async {
      int retryCount = 0;
      int mapsCount = 0;

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            home: Scaffold(
              body: NavigationRecoveryBanner(
                errorDetail: 'تعذر تحديد المسار للمحطة الحالية',
                onRetry: () => retryCount++,
                onOpenGoogleMaps: () => mapsCount++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تعذر تشغيل الملاحة'), findsOneWidget);
      expect(find.text('إعادة المحاولة'), findsOneWidget);
      expect(find.text('فتح خرائط Google'), findsOneWidget);

      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pump();
      expect(retryCount, 1);

      await tester.tap(find.text('فتح خرائط Google'));
      await tester.pump();
      expect(mapsCount, 1);
    });

    test('10. External Google Maps launcher targets current authoritative stop and returns null when completed', () {
      final activeTrip = Trip(
        id: 100,
        plannedTripDetail: [
          _makeDetail(detailId: 1, stop: stopA, actualTimestamp: '09:00'),
          _makeDetail(detailId: 2, stop: stopB),
          _makeDetail(detailId: 3, stop: stopC),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          currentStop: _stopMap(stopB),
          nextStop: _stopMap(stopC),
        ),
      );

      final resolved = NavigationLauncherHelper.resolveNextStop(activeTrip);
      expect(resolved, isNotNull);
      expect(resolved!.lat, 30.0800);
      expect(resolved.lng, 31.2800);
      expect(resolved.stopName, 'المحطة ب');

      final completedTrip = Trip(
        id: 100,
        plannedTripDetail: [
          _makeDetail(detailId: 1, stop: stopA, actualTimestamp: '09:00'),
          _makeDetail(detailId: 2, stop: stopB, actualTimestamp: '09:30'),
        ],
        lifecycle: TripLifecycle(tripPhase: 'completed'),
      );
      expect(NavigationLauncherHelper.resolveNextStop(completedTrip), isNull);
    });
  });
}
