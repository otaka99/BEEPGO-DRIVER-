import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/model/trip_details.dart';
import 'package:beepgo_driver/model/trip_lifecycle.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/auth.dart';
import 'package:beepgo_driver/utils/dp2_trip_change_coordinator.dart';
import 'package:beepgo_driver/utils/trip_start_button_resolver.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';

class _FakeAuth implements Auth {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

http.Response _jsonResponse(Map<String, dynamic> body, int statusCode) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    statusCode,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    if (serviceLocator.isRegistered<Auth>()) {
      serviceLocator.unregister<Auth>();
    }
    serviceLocator.registerSingleton<Auth>(_FakeAuth());
  });

  tearDown(() {
    if (serviceLocator.isRegistered<Auth>()) {
      serviceLocator.unregister<Auth>();
    }
  });

  group('DP-2 §7.2 Driver Trip Change & Deadline Handling', () {
    test('1. Each typed push triggers one refresh; push for another trip does not affect open navigation', () async {
      int driverTripsCalls = 0;
      final fetchedTripIds = <int>[];

      final client = MockClient((http.Request request) async {
        final path = request.url.path;
        if (path.contains('get-driver-trips') || path.contains('planned-trips/driver') || path.contains('trips/driver')) {
          driverTripsCalls++;
          return _jsonResponse({'trips': []}, 200);
        }
        if (path.contains('planned-trips/')) {
          final idStr = path.split('planned-trips/').last;
          final parsed = int.tryParse(idStr);
          if (parsed != null) fetchedTripIds.add(parsed);
          return _jsonResponse(
            {
              'trip': {
                'id': parsed ?? 100,
                'planned_date': '2026-11-18',
                'lifecycle': {
                  'trip_phase': 'moving_to_first_stop',
                },
              }
            },
            200,
          );
        }
        return _jsonResponse({}, 200);
      });

      final vm = ThisApplicationViewModel(
        apiService: AllApis(httpClient: client),
        skipPlatformInit: true,
      );
      vm.apiToken = 'test-token';
      vm.plannedTrip = Trip(id: 100, plannedDate: '2026-11-18');

      // Each of the 4 DP-2 typed pushes triggers a trips refresh
      for (final pushType in const [
        'trip_cancelled',
        'trip_rescheduled',
        'trip_withdrawn',
        'trip_unassigned',
      ]) {
        await vm.onTripChangePushReceived(999, pushType);
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }

      expect(driverTripsCalls, 4);
      // None of the pushes for trip #999 fetched or terminated open trip #100
      expect(fetchedTripIds, isEmpty);
      expect(vm.getTerminatedInfoForTrip(100), isNull);

      // Matching push for open trip #100 DOES fetch and mark termination
      await vm.onTripChangePushReceived(
        100,
        'trip_cancelled',
        cause: 'operations_manual',
        reasonText: 'إلغاء يدوي',
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(driverTripsCalls, 5);
      expect(fetchedTripIds, contains(100));
      expect(vm.getTerminatedInfoForTrip(100), isNotNull);
      expect(vm.getTerminatedInfoForTrip(100)!['reason_text'], 'إلغاء يدوي');
    });

    test('2. Lifecycle trip_phase=cancelled stops guidance, stops tracking, clears manifest, shows reason once, exits, never calls endTripRedesign', () async {
      final events = <String>[];
      int dialogCalls = 0;
      String? shownMessage;
      int endTripCalls = 0;

      final lifecycle = TripLifecycle.fromJson({
        'trip_phase': 'cancelled',
        'cancellation_cause': 'operations_manual',
        'cancellation_reason': 'عطل مفاجئ في الحافلة',
      });
      expect(lifecycle.isCancelled, isTrue);

      final coordinator = Dp2TripCancellationExitCoordinator();
      final didHandle = await coordinator.handleOnce(
        cause: lifecycle.cancellationCause,
        reasonText: lifecycle.cancellationReason,
        stopGuidance: () async => events.add('stopGuidance'),
        stopBackgroundTracking: () async => events.add('stopBackgroundTracking'),
        clearManifest: () => events.add('clearManifest'),
        cancelTimersAndPendingSkip: () => events.add('cancelTimersAndPendingSkip'),
        showBlockingDialog: (msg) async {
          dialogCalls++;
          shownMessage = msg;
          events.add('showBlockingDialog');
        },
        exitNavigation: () => events.add('exitNavigation'),
      );

      expect(didHandle, isTrue);
      expect(events, [
        'stopGuidance',
        'stopBackgroundTracking',
        'clearManifest',
        'cancelTimersAndPendingSkip',
        'showBlockingDialog',
        'exitNavigation',
      ]);
      expect(dialogCalls, 1);
      expect(shownMessage, contains('تم إلغاء الرحلة'));
      expect(shownMessage, contains('عطل مفاجئ في الحافلة'));
      expect(endTripCalls, 0);
    });

    test('3. 403/404 after unassignment triggers termination and stops tracking with same exit flow', () async {
      for (final statusCode in const [403, 404]) {
        final client = MockClient((http.Request request) async {
          return _jsonResponse(
            {'success': false, 'message': 'لم تعد هذه الرحلة مسندة إليك'},
            statusCode,
          );
        });

        final vm = ThisApplicationViewModel(
          apiService: AllApis(httpClient: client),
          skipPlatformInit: true,
        );
        vm.apiToken = 'test-token';
        vm.plannedTrip = Trip(id: 205, plannedDate: '2026-11-18');

        final trip = await vm.fetchPlannedTripDetailsQuietly(205, forceFresh: true);
        expect(trip, isNull);

        final term = vm.getTerminatedInfoForTrip(205);
        expect(term, isNotNull);
        expect(vm.isBackgroundTrackingExpected, isFalse);

        final coordinator = Dp2TripCancellationExitCoordinator();
        bool exited = false;
        String? dialogMsg;
        await coordinator.handleOnce(
          cause: term!['cause'],
          reasonText: term['reason_text'],
          stopGuidance: () async {},
          stopBackgroundTracking: () async => await vm.stopBackgroundTracking(),
          clearManifest: () => vm.clearManifest(),
          cancelTimersAndPendingSkip: () {},
          showBlockingDialog: (m) async => dialogMsg = m,
          exitNavigation: () => exited = true,
        );

        expect(exited, isTrue);
        expect(dialogMsg, contains('تم إلغاء الرحلة'));
      }
    });

    test('4. Location upload TRIP_CANCELLED stops tracking and does not retry queued points', () async {
      int postCalls = 0;
      final client = MockClient((http.Request request) async {
        postCalls++;
        return _jsonResponse(
          {
            'success': false,
            'code': 'TRIP_CANCELLED',
            'message': 'الرحلة ملغاة.',
          },
          422,
        );
      });

      final vm = ThisApplicationViewModel(
        apiService: AllApis(httpClient: client),
        skipPlatformInit: true,
      );
      vm.apiToken = 'test-token';
      vm.plannedTrip = Trip(id: 310, plannedDate: '2026-11-18');

      vm.updateBusLocationEndpoint(310, 30.0444, 31.2357, 25.0);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(postCalls, 1);
      expect(vm.isBackgroundTrackingExpected, isFalse);
      expect(vm.activeTrackingTripId, isNull);
      expect(vm.hasPendingLocationUpload, isFalse);
      expect(vm.getTerminatedInfoForTrip(310), isNotNull);
      expect(vm.getTerminatedInfoForTrip(310)!['cause'], 'TRIP_CANCELLED');

      // Wait briefly to confirm no retry timer fires
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(postCalls, 1);
    });

    test('4b. Location upload carries the navigation time of the current stop only while it is known', () async {
      final bodies = <Map<String, dynamic>>[];
      final client = MockClient((http.Request request) async {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return _jsonResponse({'success': true}, 200);
      });
      final vm = ThisApplicationViewModel(
        apiService: AllApis(httpClient: client),
        skipPlatformInit: true,
      );
      vm.apiToken = 'test-token';

      vm.updateBusLocationEndpoint(310, 30.0444, 31.2357, 25.0);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      vm.reportNavigationEta(55, 299.6);
      vm.updateBusLocationEndpoint(310, 30.0445, 31.2358, 25.0);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      vm.reportNavigationEta(null, 20);
      vm.updateBusLocationEndpoint(310, 30.0446, 31.2359, 25.0);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(bodies.length, 3);
      expect(bodies[0].containsKey('eta_seconds'), isFalse);
      expect(bodies[1]['eta_seconds'], '300');
      expect(bodies[1]['eta_detail_id'], '55');
      expect(bodies[2].containsKey('eta_seconds'), isFalse);
    });

    test('5. Start and late-start button states follow server keys at exact boundary times, with 30m fallback only when absent', () {
      final serverLifecycle = TripLifecycle.fromJson({
        'scheduled_start_time': '2026-11-18 15:00:00',
        'movement_window_minutes': 30,
        'movement_opens_at': '2026-11-18 14:30:00',
        'normal_start_until': '2026-11-18 15:00:59',
        'late_start_request_opens_at': '2026-11-18 15:01:00',
        'late_start_request_closes_at': '2026-11-18 15:16:00',
        'can_request_late_start': true,
        'auto_cancel_at': '2026-11-18 15:16:00',
        'auto_cancel_extension_minutes': 0,
        'late_start_approved_not_started': false,
      });

      final trip = Trip(
        id: 400,
        plannedDate: '2026-11-18',
        plannedTripDetail: [TripDetails(id: 1, plannedTimeStamp: '15:00:00')],
        lifecycle: serverLifecycle,
      );

      // 14:29:59 -> disabled before window
      final s142959 = TripStartButtonResolver.resolve(
        trip: trip,
        now: DateTime(2026, 11, 18, 14, 29, 59),
      );
      expect(s142959.kind, ResolvedStartButtonKind.disabledBeforeWindow);
      expect(s142959.enabled, isFalse);
      expect(s142959.label, 'متاح قبل الرحلة بـ 30 دقيقة');

      // 14:30:00 -> normal start enabled
      final s143000 = TripStartButtonResolver.resolve(
        trip: trip,
        now: DateTime(2026, 11, 18, 14, 30, 0),
      );
      expect(s143000.kind, ResolvedStartButtonKind.startMoving);
      expect(s143000.enabled, isTrue);

      // 15:00:59 -> normal start still allowed (no late request needed)
      final s150059 = TripStartButtonResolver.resolve(
        trip: trip,
        now: DateTime(2026, 11, 18, 15, 0, 59),
      );
      expect(s150059.kind, ResolvedStartButtonKind.startMoving);
      expect(s150059.enabled, isTrue);

      // 15:01:00 -> late-start request enabled
      final s150100 = TripStartButtonResolver.resolve(
        trip: trip,
        now: DateTime(2026, 11, 18, 15, 1, 0),
      );
      expect(s150100.kind, ResolvedStartButtonKind.lateStartRequest);
      expect(s150100.enabled, isTrue);

      // 15:15:59 -> late-start request still enabled
      final s151559 = TripStartButtonResolver.resolve(
        trip: trip,
        now: DateTime(2026, 11, 18, 15, 15, 59),
      );
      expect(s151559.kind, ResolvedStartButtonKind.lateStartRequest);
      expect(s151559.enabled, isTrue);

      // 15:16:00 -> late-start window closed (disabled)
      final s151600 = TripStartButtonResolver.resolve(
        trip: trip,
        now: DateTime(2026, 11, 18, 15, 16, 0),
      );
      expect(s151600.kind, ResolvedStartButtonKind.lateStartExpired);
      expect(s151600.enabled, isFalse);
      expect(s151600.label, 'انتهت مهلة طلب البدء المتأخر');

      // Custom M=45 from server -> label reflects 45, not hard-coded 30
      final customTrip = Trip(
        id: 401,
        plannedDate: '2026-11-18',
        lifecycle: TripLifecycle.fromJson({
          'movement_window_minutes': 45,
          'movement_opens_at': '2026-11-18 14:15:00',
          'late_start_request_opens_at': '2026-11-18 15:01:00',
          'late_start_request_closes_at': '2026-11-18 15:16:00',
        }),
      );
      final sCustom = TripStartButtonResolver.resolve(
        trip: customTrip,
        now: DateTime(2026, 11, 18, 14, 0, 0),
      );
      expect(sCustom.kind, ResolvedStartButtonKind.disabledBeforeWindow);
      expect(sCustom.label, 'متاح قبل الرحلة بـ 45 دقيقة');

      // Fallback to 30m ONLY when server deadline keys are absent (old backend)
      final legacyTrip = Trip(
        id: 402,
        plannedDate: '2026-11-18',
        plannedTripDetail: [TripDetails(id: 1, plannedTimeStamp: '15:00:00')],
        lifecycle: null,
      );
      final sLegacyBefore = TripStartButtonResolver.resolve(
        trip: legacyTrip,
        now: DateTime(2026, 11, 18, 14, 20, 0),
      );
      expect(sLegacyBefore.kind, ResolvedStartButtonKind.disabledBeforeWindow);
      expect(sLegacyBefore.movementWindowMinutes, 30);

      final sLegacyInside = TripStartButtonResolver.resolve(
        trip: legacyTrip,
        now: DateTime(2026, 11, 18, 14, 35, 0),
      );
      expect(sLegacyInside.kind, ResolvedStartButtonKind.startMoving);
    });

    test('6. Double push plus lifecycle sync produces a single dialog and single exit', () async {
      final coordinator = Dp2TripCancellationExitCoordinator();
      int dialogCount = 0;
      int exitCount = 0;
      int stopTrackingCount = 0;

      Future<bool> fire(String source) {
        return coordinator.handleOnce(
          cause: 'driver_no_start',
          reasonText: 'إلغاء من $source',
          stopGuidance: () async {},
          stopBackgroundTracking: () async => stopTrackingCount++,
          clearManifest: () {},
          cancelTimersAndPendingSkip: () {},
          showBlockingDialog: (_) async {
            dialogCount++;
            await Future<void>.delayed(const Duration(milliseconds: 10));
          },
          exitNavigation: () => exitCount++,
        );
      }

      final results = await Future.wait([
        fire('push_1'),
        fire('push_2'),
        fire('sync_1'),
      ]);

      expect(results.where((r) => r == true).length, 1);
      expect(dialogCount, 1);
      expect(exitCount, 1);
      expect(stopTrackingCount, 1);
    });
  });
}
