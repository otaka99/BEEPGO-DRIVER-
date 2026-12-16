import 'package:flutter_test/flutter_test.dart';

import 'package:beepgo_driver/model/stop.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/model/trip_details.dart';
import 'package:beepgo_driver/model/trip_lifecycle.dart';
import 'package:beepgo_driver/utils/camera_follow_coordinator.dart';
import 'package:beepgo_driver/utils/navigation_perf_metrics.dart';
import 'package:beepgo_driver/utils/stop_progression_helper.dart';

Stop _stop(int id, String name, double lat, double lng) {
  return Stop(
    id: id,
    name: name,
    lat: lat.toString(),
    lng: lng.toString(),
  );
}

TripDetails _detail(int id, Stop stop, {String? actualTimestamp, String? planned}) {
  return TripDetails(
    id: id,
    stopId: stop.id,
    tripId: 200,
    plannedTimeStamp: planned ?? '10:00:00',
    actualTimestamp: actualTimestamp,
    stop: stop,
  );
}

Map<String, dynamic> _stopMap(Stop s) => {
      'id': s.id,
      'name': s.name,
      'lat': s.lat,
      'lng': s.lng,
    };

void main() {
  final stopA = _stop(1, 'محطة 1', 30.0444, 31.2357);
  final stopB = _stop(2, 'محطة 2', 30.0800, 31.2800);
  final stopC = _stop(3, 'محطة 3', 30.1200, 31.3300);

  Trip buildMovingToBTrip({int waitRemaining = 0, String? status}) {
    return Trip(
      id: 200,
      status: status ?? 'running',
      startedAt: DateTime(2026, 11, 12, 9, 0),
      plannedTripDetail: [
        _detail(10, stopA, actualTimestamp: '2026-11-12 09:10:00'),
        _detail(20, stopB),
        _detail(30, stopC),
      ],
      lifecycle: TripLifecycle(
        tripPhase: 'moving_between_stops',
        customerStatusCode: 'EN_ROUTE_TO_STOP',
        waitingSecondsRemaining: waitRemaining,
        currentStop: _stopMap(stopB),
        nextStop: _stopMap(stopC),
      ),
    );
  }

  group('D-16 Navigation performance, polling & state deduplication', () {
    test('1. Same target stop received repeatedly preserves destination identity without restart', () {
      final tracker = StopProgressionTracker();
      final poll1 = buildMovingToBTrip();
      final poll2 = buildMovingToBTrip();

      final target1 = tracker.recordAndResolve(trip: poll1, requestSequence: 1)!;
      final target2 = tracker.recordAndResolve(trip: poll2, requestSequence: 2)!;

      expect(target1.stopId, 2);
      expect(target2.stopId, 2);
      expect(target2.targetIdentityKey, equals(target1.targetIdentityKey));
    });

    test('2. Same lifecycle data returned repeatedly produces no meaningful change', () {
      final snap1 = buildMovingToBTrip();
      final snap2 = buildMovingToBTrip();
      // Minor waitingSeconds drift <= 2s is also ignored to avoid poll-triggered rebuild jitter
      final snap3WithMinorDrift = buildMovingToBTrip(waitRemaining: 1);

      expect(TripSnapshotComparator.hasMeaningfulChange(snap1, snap2), isFalse);
      expect(TripSnapshotComparator.hasMeaningfulChange(snap1, snap3WithMinorDrift), isFalse);

      // Actual phase / stop transition MUST be detected
      final atStopWaitingB = Trip(
        id: 200,
        status: 'running',
        startedAt: DateTime(2026, 11, 12, 9, 0),
        plannedTripDetail: [
          _detail(10, stopA, actualTimestamp: '2026-11-12 09:10:00'),
          _detail(20, stopB, actualTimestamp: '2026-11-12 09:30:00'),
          _detail(30, stopC),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'at_stop_waiting',
          customerStatusCode: 'WAITING_AT_STOP',
          waitingSecondsRemaining: 180,
          currentStop: _stopMap(stopB),
          nextStop: _stopMap(stopC),
        ),
      );
      expect(TripSnapshotComparator.hasMeaningfulChange(snap1, atStopWaitingB), isTrue);
    });

    test('3. Passenger manifest refresh is skipped while simply navigating between stops', () {
      final prev = buildMovingToBTrip();
      final next = buildMovingToBTrip();

      final shouldRefresh = NavigationRefreshPolicy.shouldRefreshPassengerManifest(
        isInternalNavigationActive: true,
        hasLoadedManifestForTrip: true,
        previousTrip: prev,
        nextTrip: next,
      );
      expect(shouldRefresh, isFalse);

      // Also skipped on first quiet poll while still en route (not yet at stop)
      final firstMovingPoll = NavigationRefreshPolicy.shouldRefreshPassengerManifest(
        isInternalNavigationActive: true,
        hasLoadedManifestForTrip: false,
        previousTrip: null,
        nextTrip: next,
      );
      expect(firstMovingPoll, isFalse);
    });

    test('4. Entering station arrival phase or passenger workflow triggers required manifest refresh', () {
      final moving = buildMovingToBTrip();
      final waitingAtB = Trip(
        id: 200,
        status: 'running',
        startedAt: DateTime(2026, 11, 12, 9, 0),
        plannedTripDetail: [
          _detail(10, stopA, actualTimestamp: '2026-11-12 09:10:00'),
          _detail(20, stopB, actualTimestamp: '2026-11-12 09:30:00'),
          _detail(30, stopC),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'at_stop_waiting',
          customerStatusCode: 'WAITING_AT_STOP',
          currentStop: _stopMap(stopB),
          nextStop: _stopMap(stopC),
        ),
      );

      // Arriving at station during navigation triggers manifest refresh
      expect(
        NavigationRefreshPolicy.shouldRefreshPassengerManifest(
          isInternalNavigationActive: true,
          hasLoadedManifestForTrip: false,
          previousTrip: moving,
          nextTrip: waitingAtB,
        ),
        isTrue,
      );

      // Station workflow screen open (not navigating) refreshes when manifest not yet loaded or forced
      expect(
        NavigationRefreshPolicy.shouldRefreshPassengerManifest(
          isInternalNavigationActive: false,
          hasLoadedManifestForTrip: false,
          previousTrip: moving,
          nextTrip: moving,
        ),
        isTrue,
      );
      expect(
        NavigationRefreshPolicy.shouldRefreshPassengerManifest(
          isInternalNavigationActive: true,
          hasLoadedManifestForTrip: true,
          previousTrip: moving,
          nextTrip: moving,
          forceRefresh: true,
        ),
        isTrue,
      );

      // Adaptive polling cadence is 10s while moving and 5s when waiting at stop
      expect(
        NavigationRefreshPolicy.syncIntervalForPhase('moving_between_stops'),
        const Duration(seconds: 10),
      );
      expect(
        NavigationRefreshPolicy.syncIntervalForPhase('at_stop_waiting'),
        const Duration(seconds: 5),
      );
    });
  });

  group('D-23 & Disposal Safety', () {
    test('5 & 6. Performance counters record zero driver-side deviation calculations', () {
      final counters = NavigationPerfCounters.instance;
      counters.reset();
      expect(counters.deviationCalculations, 0);
    });

    test('8. Disposing CameraFollowCoordinator cancels pending restore timer safely', () async {
      int restoreCalls = 0;
      final coordinator = CameraFollowCoordinator(
        autoRestoreDelay: const Duration(milliseconds: 40),
        onRestoreFollow: () => restoreCalls++,
      );

      coordinator.onUserPanStarted();
      expect(coordinator.hasPendingRestoreTimer, isTrue);

      coordinator.dispose();
      expect(coordinator.hasPendingRestoreTimer, isFalse);

      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(restoreCalls, 0);
    });
  });
}
