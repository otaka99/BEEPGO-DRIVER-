import 'package:ezbusdriver/model/stop.dart';
import 'package:ezbusdriver/model/trip.dart';
import 'package:ezbusdriver/model/trip_details.dart';
import 'package:ezbusdriver/services/trip_readiness_alarm_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    tz.initializeTimeZones();
  });

  group('WP-H: TripReadinessAlarmService (D-27, O-14, O-17)', () {
    late TripReadinessAlarmService alarmService;

    setUp(() {
      alarmService = TripReadinessAlarmService();
    });

    test('getTripScheduledStartTime parses plannedDate and plannedTimeStamp correctly', () {
      final trip = Trip(
        id: 801,
        plannedDate: '2026-11-25',
        plannedTripDetail: [
          TripDetails(
            id: 1,
            plannedTimeStamp: '08:45:00',
            stop: Stop(id: 1, name: 'First Station'),
          ),
        ],
      );

      final dt = alarmService.getTripScheduledStartTime(trip);
      expect(dt, isNotNull);
      expect(dt!.year, equals(2026));
      expect(dt.month, equals(11));
      expect(dt.day, equals(25));
      expect(dt.hour, equals(8));
      expect(dt.minute, equals(45));
    });

    test('cancelTripAlarms removes tracked notifications for the trip', () async {
      await alarmService.cancelTripAlarms(999);
      expect(alarmService.scheduledNotificationIdsByTrip.containsKey(999), isFalse);
    });

    test('handleTripPushEvent cancels alarms on terminating pushes', () async {
      // Simulate cancelled trip
      await alarmService.handleTripPushEvent('trip_cancelled', 801);
      expect(alarmService.scheduledNotificationIdsByTrip.containsKey(801), isFalse);

      // Simulate unassigned trip
      await alarmService.handleTripPushEvent('trip_unassigned', 802);
      expect(alarmService.scheduledNotificationIdsByTrip.containsKey(802), isFalse);

      // Simulate withdrawn trip
      await alarmService.handleTripPushEvent('trip_withdrawn', 803);
      expect(alarmService.scheduledNotificationIdsByTrip.containsKey(803), isFalse);
    });

    test('handleTripPushEvent reschedules on trip_rescheduled', () async {
      final rescheduledTrip = Trip(
        id: 804,
        plannedDate: '2026-12-01',
        plannedTripDetail: [
          TripDetails(id: 1, plannedTimeStamp: '09:00:00'),
        ],
      );

      await alarmService.handleTripPushEvent(
        'trip_rescheduled',
        804,
        updatedTrip: rescheduledTrip,
      );

      // Future date scheduled
      expect(alarmService.scheduledNotificationIdsByTrip.containsKey(804), isTrue);
    });

    test('syncAlarmsForTrips removes alarms for unlisted trips', () async {
      final tripA = Trip(id: 810, plannedDate: '2026-12-01', plannedTripDetail: [TripDetails(id: 1, plannedTimeStamp: '09:00:00')]);
      final tripB = Trip(id: 811, plannedDate: '2026-12-01', plannedTripDetail: [TripDetails(id: 2, plannedTimeStamp: '10:00:00')]);

      // Schedule both
      await alarmService.syncAlarmsForTrips([tripA, tripB]);
      expect(alarmService.scheduledNotificationIdsByTrip.containsKey(810), isTrue);
      expect(alarmService.scheduledNotificationIdsByTrip.containsKey(811), isTrue);

      // Sync with only tripA -> tripB should be cancelled and removed
      await alarmService.syncAlarmsForTrips([tripA]);
      expect(alarmService.scheduledNotificationIdsByTrip.containsKey(810), isTrue);
      expect(alarmService.scheduledNotificationIdsByTrip.containsKey(811), isFalse);
    });
  });
}
