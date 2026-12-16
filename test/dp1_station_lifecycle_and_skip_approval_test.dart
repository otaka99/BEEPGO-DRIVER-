import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/gui/widgets/no_show_bottom_sheet.dart';
import 'package:beepgo_driver/gui/widgets/pending_skip_banner.dart';
import 'package:beepgo_driver/gui/widgets/skip_stop_bottom_sheet.dart';
import 'package:beepgo_driver/model/stop.dart';
import 'package:beepgo_driver/model/stop_skip_request.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/model/trip_details.dart';
import 'package:beepgo_driver/model/trip_lifecycle.dart';
import 'package:beepgo_driver/utils/dp1_station_flow_coordinator.dart';
import 'package:beepgo_driver/utils/stop_progression_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Stop _stop(int id, String name, double lat, double lng) {
  return Stop(id: id, name: name, lat: lat.toString(), lng: lng.toString());
}

TripDetails _detail({
  required int id,
  required Stop stop,
  int? sequence,
  String? plannedTs,
  String? actualTs,
  String? arrivedAt,
  String? departedAt,
  bool isSkipped = false,
  String? skippedAt,
  StopSkipRequest? skipRequest,
}) {
  return TripDetails(
    id: id,
    stopId: stop.id,
    tripId: 500,
    sequence: sequence,
    plannedTimeStamp: plannedTs ?? '10:00:00',
    actualTimestamp: actualTs,
    arrivedAt: arrivedAt,
    departedAt: departedAt,
    isSkipped: isSkipped,
    skippedAt: skippedAt,
    skipRequest: skipRequest,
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
  final stopA = _stop(10, 'محطة أ', 30.0444, 31.2357);
  final stopB = _stop(20, 'محطة ب', 30.0800, 31.2800);
  final stopC = _stop(30, 'محطة ج', 30.1200, 31.3300);

  group('DP-1 Stop Progression, Explicit Departure & Sequence', () {
    test('1. Departed stop is never a target even if lifecycle still points to it', () {
      final trip = Trip(
        id: 500,
        plannedTripDetail: [
          _detail(
            id: 101,
            stop: stopA,
            sequence: 1,
            arrivedAt: '2026-11-18 09:00:00',
            departedAt: '2026-11-18 09:02:00',
          ),
          _detail(id: 102, stop: stopB, sequence: 2),
          _detail(id: 103, stop: stopC, sequence: 3),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'at_stop_waiting',
          lifecycleMode: 'explicit_departure',
          currentDetailId: 101,
          currentStop: _stopMap(stopA),
          nextDetailId: 102,
          nextStop: _stopMap(stopB),
        ),
      );

      final resolved = StopProgressionHelper.resolveAuthoritativeTargetStop(trip);
      expect(resolved, isNotNull);
      expect(resolved!.detailId, 102);
      expect(resolved.stopId, 20);
    });

    test('2. Stale "waiting at A" snapshot after a successful depart is rejected', () async {
      final tracker = StopProgressionTracker();
      final coordinator = Dp1StationFlowCoordinator();

      final waitingAtA = Trip(
        id: 500,
        plannedTripDetail: [
          _detail(
            id: 101,
            stop: stopA,
            sequence: 1,
            arrivedAt: '2026-11-18 09:00:00',
          ),
          _detail(id: 102, stop: stopB, sequence: 2),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'at_stop_waiting',
          lifecycleMode: 'explicit_departure',
          currentDetailId: 101,
          currentStop: _stopMap(stopA),
          canDepart: true,
        ),
      );

      final initialTarget = tracker.recordAndResolve(trip: waitingAtA, requestSequence: 1);
      expect(initialTarget?.detailId, 101);

      final departResult = await coordinator.executeDepartStop(
        plannedTripId: 500,
        plannedTripDetailId: 101,
        stopId: 10,
        tracker: tracker,
        sendDepartStop: ({
          required int plannedTripId,
          required int plannedTripDetailId,
          required String requestId,
        }) async =>
            {'success': true, 'code': 'STOP_DEPARTED'},
        onResync: () async {},
      );
      expect(departResult.outcome, DepartStopOutcome.departed);

      // Now a stale poll returns "at_stop_waiting at A" with a higher request sequence
      expect(
        tracker.shouldAcceptUpdate(trip: waitingAtA, requestSequence: 2),
        isFalse,
      );

      final resolvedAfterStale = tracker.recordAndResolve(trip: waitingAtA, requestSequence: 2);
      expect(resolvedAfterStale?.detailId, 102);
      expect(resolvedAfterStale?.stopId, 20);
    });

    test('3. Fresh tracker after restart with server departed_at resolves directly to B', () {
      final freshTracker = StopProgressionTracker();
      final serverTrip = Trip(
        id: 500,
        plannedTripDetail: [
          _detail(
            id: 101,
            stop: stopA,
            sequence: 1,
            actualTs: '2026-11-18 09:00:00',
            arrivedAt: '2026-11-18 09:00:00',
            departedAt: '2026-11-18 09:02:00',
          ),
          _detail(id: 102, stop: stopB, sequence: 2),
          _detail(id: 103, stop: stopC, sequence: 3),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          lifecycleMode: 'explicit_departure',
          currentDetailId: 102,
          currentStop: _stopMap(stopB),
          nextDetailId: 103,
          nextStop: _stopMap(stopC),
        ),
      );

      final resolved = freshTracker.recordAndResolve(trip: serverTrip);
      expect(resolved, isNotNull);
      expect(resolved!.detailId, 102);
      expect(resolved.stopId, 20);
      expect(freshTracker.departedDetailIds, contains(101));
    });

    test('4. Unsorted plannedTripDetail entries are sorted canonically by sequence', () {
      final unsortedTrip = Trip(
        id: 500,
        plannedTripDetail: [
          _detail(id: 303, stop: stopC, sequence: 3, plannedTs: '10:30:00'),
          _detail(id: 101, stop: stopA, sequence: 1, plannedTs: '10:00:00'),
          _detail(id: 202, stop: stopB, sequence: 2, plannedTs: '10:15:00'),
        ],
      );

      final ordered = StopProgressionHelper.canonicalDetails(unsortedTrip);
      expect(ordered.map((d) => d.id).toList(), [101, 202, 303]);

      final resolved = StopProgressionHelper.resolveAuthoritativeTargetStop(unsortedTrip);
      expect(resolved?.detailId, 101);
      expect(resolved?.detailIndex, 0);
      expect(resolved?.sequence, 1);
    });

    test('TripLifecycle default arrivalRadiusMeters fallback is 200.0', () {
      final lc = TripLifecycle.fromJson({'trip_phase': 'moving_to_first_stop'});
      expect(lc.arrivalRadiusMeters, 200.0);
    });
  });

  group('DP-1 Pending Skip Banner, Withdraw, Decisions & Restart Recovery', () {
    testWidgets('5. Pending skip keeps target and shows banner; withdraw clears it', (tester) async {
      final pending = const PendingSkipRequestSummary(
        id: 91,
        plannedTripDetailId: 102,
        stopId: 20,
        stopName: 'محطة ب',
        status: 'pending',
        reasonCode: 'road_closed',
      );
      final tripWithPending = Trip(
        id: 500,
        plannedTripDetail: [
          _detail(
            id: 101,
            stop: stopA,
            sequence: 1,
            arrivedAt: '2026-11-18 09:00:00',
            departedAt: '2026-11-18 09:02:00',
          ),
          _detail(id: 102, stop: stopB, sequence: 2),
          _detail(id: 103, stop: stopC, sequence: 3),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          lifecycleMode: 'explicit_departure',
          currentDetailId: 102,
          currentStop: _stopMap(stopB),
          pendingSkipRequest: pending,
        ),
      );

      // Target stays on Stop B while pending
      final target = StopProgressionHelper.resolveAuthoritativeTargetStop(tripWithPending);
      expect(target?.detailId, 102);

      PendingSkipRequestSummary? currentBanner =
          Dp1StationFlowCoordinator.extractPendingSkipRequest(tripWithPending);
      expect(currentBanner?.id, 91);

      int? withdrawnId;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (ctx, setState) {
                if (currentBanner == null) {
                  return const Text('NO_BANNER');
                }
                return PendingSkipBanner(
                  request: currentBanner!,
                  onWithdraw: () {
                    withdrawnId = currentBanner!.id;
                    setState(() {
                      currentBanner = null;
                    });
                  },
                );
              },
            ),
          ),
        ),
      );

      expect(find.byKey(const ValueKey('pending_skip_request_banner')), findsOneWidget);
      expect(find.text('بانتظار موافقة العمليات'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('pending_skip_withdraw_btn')));
      await tester.pumpAndSettle();

      expect(withdrawnId, 91);
      expect(find.byKey(const ValueKey('pending_skip_request_banner')), findsNothing);
      expect(find.text('NO_BANNER'), findsOneWidget);
    });

    test('6 & 12. Sync decision recovery (without push): rejected shows dialog once then acknowledges; approved navigates to next station', () async {
      final coordinator = Dp1StationFlowCoordinator();
      final tracker = StopProgressionTracker();

      final rejectedTrip = Trip(
        id: 500,
        plannedTripDetail: [
          _detail(id: 101, stop: stopA, sequence: 1, departedAt: '2026-11-18 09:02:00'),
          _detail(id: 102, stop: stopB, sequence: 2),
          _detail(id: 103, stop: stopC, sequence: 3),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          currentDetailId: 102,
          currentStop: _stopMap(stopB),
          lastSkipRequestDecision: const SkipRequestDecision(
            id: 701,
            plannedTripDetailId: 102,
            stopId: 20,
            stopName: 'محطة ب',
            status: 'rejected',
            reviewNote: 'يرجى المحاولة من المدخل الجانبي',
            reviewedAt: '2026-11-18 09:10:00',
          ),
        ),
      );

      final acknowledged = <int>[];
      final rejectedReasons = <String>[];
      int approvedCount = 0;

      // First sync recovers rejection -> shows dialog once & calls acknowledge
      final handledFirst = await coordinator.processRecoveredDecision(
        trip: rejectedTrip,
        sendAcknowledge: (id) async => acknowledged.add(id),
        onApproved: (_) async => approvedCount++,
        onRejected: (d) async => rejectedReasons.add(d.reviewNote ?? ''),
      );
      expect(handledFirst, isTrue);
      expect(rejectedReasons, ['يرجى المحاولة من المدخل الجانبي']);
      expect(acknowledged, [701]);
      expect(approvedCount, 0);
      expect(coordinator.hasPriorRejectionForDetail(102), isTrue);

      // Station stays on B after rejection
      expect(tracker.recordAndResolve(trip: rejectedTrip)?.detailId, 102);

      // Second sync with same unacknowledged decision does NOT show dialog a second time
      final handledSecond = await coordinator.processRecoveredDecision(
        trip: rejectedTrip,
        sendAcknowledge: (id) async => acknowledged.add(id),
        onApproved: (_) async => approvedCount++,
        onRejected: (d) async => rejectedReasons.add(d.reviewNote ?? ''),
      );
      expect(handledSecond, isFalse);
      expect(rejectedReasons.length, 1);

      // Now Operations approves a new request (id 702) -> lifecycle advances to Stop C & auto-acknowledges
      final approvedTrip = Trip(
        id: 500,
        plannedTripDetail: [
          _detail(id: 101, stop: stopA, sequence: 1, departedAt: '2026-11-18 09:02:00'),
          _detail(id: 102, stop: stopB, sequence: 2, isSkipped: true, skippedAt: '2026-11-18 09:15:00'),
          _detail(id: 103, stop: stopC, sequence: 3),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          currentDetailId: 103,
          currentStop: _stopMap(stopC),
          lastSkipRequestDecision: const SkipRequestDecision(
            id: 702,
            plannedTripDetailId: 102,
            stopId: 20,
            stopName: 'محطة ب',
            status: 'approved',
            reviewedAt: '2026-11-18 09:15:00',
          ),
        ),
      );

      final handledApproved = await coordinator.processRecoveredDecision(
        trip: approvedTrip,
        sendAcknowledge: (id) async => acknowledged.add(id),
        onApproved: (_) async => approvedCount++,
        onRejected: (d) async => rejectedReasons.add(d.reviewNote ?? ''),
      );
      expect(handledApproved, isTrue);
      expect(approvedCount, 1);
      expect(acknowledged, [701, 702]);

      final nextTarget = tracker.recordAndResolve(trip: approvedTrip);
      expect(nextTarget?.detailId, 103);
      expect(nextTarget?.stopId, 30);
    });

    test('13. App restart with server-side pending/decided request restores banner and decision state', () async {
      // Fresh coordinator & fresh tracker simulating a cold app restart
      final restartedCoordinator = Dp1StationFlowCoordinator();
      final restartedTracker = StopProgressionTracker();

      final tripWithPendingOnServer = Trip(
        id: 500,
        plannedTripDetail: [
          _detail(id: 101, stop: stopA, sequence: 1, departedAt: '2026-11-18 09:02:00'),
          _detail(
            id: 102,
            stop: stopB,
            sequence: 2,
            skipRequest: const StopSkipRequest(
              id: 888,
              plannedTripId: 500,
              plannedTripDetailId: 102,
              stopId: 20,
              stopName: 'محطة ب',
              status: 'pending',
            ),
          ),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          currentDetailId: 102,
          currentStop: _stopMap(stopB),
        ),
      );

      final restoredBanner = Dp1StationFlowCoordinator.extractPendingSkipRequest(
        tripWithPendingOnServer,
      );
      expect(restoredBanner, isNotNull);
      expect(restoredBanner!.id, 888);
      expect(restartedTracker.recordAndResolve(trip: tripWithPendingOnServer)?.detailId, 102);

      // Restart after decision happened while app was closed (recovered via /skip-requests list)
      final tripAfterDecisionWhileClosed = Trip(
        id: 500,
        plannedTripDetail: [
          _detail(id: 101, stop: stopA, sequence: 1, departedAt: '2026-11-18 09:02:00'),
          _detail(id: 102, stop: stopB, sequence: 2),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          currentDetailId: 102,
          currentStop: _stopMap(stopB),
        ),
      );
      final serverRequests = [
        const StopSkipRequest(
          id: 888,
          plannedTripId: 500,
          plannedTripDetailId: 102,
          stopId: 20,
          stopName: 'محطة ب',
          status: 'rejected',
          reviewNote: 'الطريق مفتوح الآن',
          reviewedAt: '2026-11-18 09:20:00',
        ),
      ];

      String? capturedReason;
      int? ackedId;
      final processed = await restartedCoordinator.processRecoveredDecision(
        trip: tripAfterDecisionWhileClosed,
        serverSkipRequests: serverRequests,
        sendAcknowledge: (id) async => ackedId = id,
        onApproved: (_) async {},
        onRejected: (d) async => capturedReason = d.reviewNote,
      );
      expect(processed, isTrue);
      expect(capturedReason, 'الطريق مفتوح الآن');
      expect(ackedId, 888);
    });
  });

  group('DP-1 Single-Flight Guards, Failed Depart & Confirm Arrival Hardening', () {
    test('7. Double-tap depart / arrive / skip sends only one request', () async {
      final coordinator = Dp1StationFlowCoordinator();
      final tracker = StopProgressionTracker();

      // Double-tap arrive
      int arriveCalls = 0;
      final arriveCompleter = Completer<Map<String, dynamic>>();
      final a1 = coordinator.executeConfirmArrival(
        plannedTripId: 500,
        plannedTripDetailId: 101,
        lat: 30.0444,
        lng: 31.2357,
        sendConfirmArrival: ({
          required int plannedTripId,
          required int? plannedTripDetailId,
          required double lat,
          required double lng,
        }) {
          arriveCalls++;
          return arriveCompleter.future;
        },
        onResync: () async {},
      );
      final a2 = coordinator.executeConfirmArrival(
        plannedTripId: 500,
        plannedTripDetailId: 101,
        lat: 30.0444,
        lng: 31.2357,
        sendConfirmArrival: ({
          required int plannedTripId,
          required int? plannedTripDetailId,
          required double lat,
          required double lng,
        }) {
          arriveCalls++;
          return arriveCompleter.future;
        },
        onResync: () async {},
      );
      arriveCompleter.complete({'success': true});
      final arriveResults = await Future.wait([a1, a2]);
      expect(arriveCalls, 1);
      expect(arriveResults[0].outcome, ConfirmArrivalOutcome.arrived);
      expect(arriveResults[1].outcome, ConfirmArrivalOutcome.ignoredInFlight);

      // Double-tap depart
      int departCalls = 0;
      final departCompleter = Completer<Map<String, dynamic>>();
      final d1 = coordinator.executeDepartStop(
        plannedTripId: 500,
        plannedTripDetailId: 101,
        tracker: tracker,
        sendDepartStop: ({
          required int plannedTripId,
          required int plannedTripDetailId,
          required String requestId,
        }) {
          departCalls++;
          return departCompleter.future;
        },
        onResync: () async {},
      );
      final d2 = coordinator.executeDepartStop(
        plannedTripId: 500,
        plannedTripDetailId: 101,
        tracker: tracker,
        sendDepartStop: ({
          required int plannedTripId,
          required int plannedTripDetailId,
          required String requestId,
        }) {
          departCalls++;
          return departCompleter.future;
        },
        onResync: () async {},
      );
      departCompleter.complete({'success': true});
      final departResults = await Future.wait([d1, d2]);
      expect(departCalls, 1);
      expect(departResults[0].outcome, DepartStopOutcome.departed);
      expect(departResults[1].outcome, DepartStopOutcome.ignoredInFlight);

      // Double-tap skip
      int skipCalls = 0;
      final skipCompleter = Completer<Map<String, dynamic>>();
      final s1 = coordinator.executeSkipSubmit(sendSubmit: () {
        skipCalls++;
        return skipCompleter.future;
      });
      final s2 = coordinator.executeSkipSubmit(sendSubmit: () {
        skipCalls++;
        return skipCompleter.future;
      });
      skipCompleter.complete({'success': true, 'code': 'STOP_SKIP_REQUEST_PENDING'});
      final skipResults = await Future.wait([s1, s2]);
      expect(skipCalls, 1);
      expect(skipResults[0]?['success'], isTrue);
      expect(skipResults[1], isNull);
    });

    test('8. Failed or timed-out depart does NOT advance locally and keeps request_id for retry', () async {
      final coordinator = Dp1StationFlowCoordinator();
      final tracker = StopProgressionTracker();
      final sentRequestIds = <String>[];
      int resyncCalls = 0;

      final failResult = await coordinator.executeDepartStop(
        plannedTripId: 500,
        plannedTripDetailId: 101,
        stopId: 10,
        tracker: tracker,
        sendDepartStop: ({
          required int plannedTripId,
          required int plannedTripDetailId,
          required String requestId,
        }) async {
          sentRequestIds.add(requestId);
          throw TimeoutException('network timeout');
        },
        onResync: () async => resyncCalls++,
      );

      expect(failResult.outcome, DepartStopOutcome.failed);
      expect(resyncCalls, 1);
      expect(tracker.departedDetailIds, isEmpty);
      expect(tracker.completedDetailIds, isEmpty);

      // Retrying reuses the exact same request_id
      final retryResult = await coordinator.executeDepartStop(
        plannedTripId: 500,
        plannedTripDetailId: 101,
        stopId: 10,
        tracker: tracker,
        sendDepartStop: ({
          required int plannedTripId,
          required int plannedTripDetailId,
          required String requestId,
        }) async {
          sentRequestIds.add(requestId);
          return {'success': true, 'code': 'STOP_DEPARTED'};
        },
        onResync: () async => resyncCalls++,
      );

      expect(retryResult.outcome, DepartStopOutcome.departed);
      expect(sentRequestIds.length, 2);
      expect(sentRequestIds[0], equals(sentRequestIds[1]));
      expect(tracker.departedDetailIds, contains(101));
    });

    test('10 & 11. Central API helper attaches capability header on all calls, sends planned_trip_detail_id on confirmArrival, and ARRIVAL_DETAIL_ID_REQUIRED triggers resync', () async {
      // Static helper checks
      final jsonHeaders = AllApis.buildHeaders(token: 'tok-1');
      expect(
        jsonHeaders[AllApis.clientCapabilitiesHeader],
        AllApis.clientCapabilitiesValue,
      );
      expect(jsonHeaders['Authorization'], 'Bearer tok-1');
      expect(jsonHeaders['Content-Type'], 'application/json');

      final mpHeaders = AllApis.buildMultipartHeaders(token: 'tok-1');
      expect(
        mpHeaders[AllApis.clientCapabilitiesHeader],
        AllApis.clientCapabilitiesValue,
      );
      expect(mpHeaders.containsKey('Content-Type'), isFalse);

      // Verify actual requests via MockClient
      final capturedRequests = <http.BaseRequest>[];
      final mockClient = MockClient((request) async {
        capturedRequests.add(request);
        if (request.url.path.endsWith('confirm-arrival')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['planned_trip_detail_id'], 102);
          return http.Response(jsonEncode({'success': true}), 200);
        }
        if (request.url.path.endsWith('depart-stop')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['planned_trip_detail_id'], 102);
          expect(body['request_id'], 'req-abc');
          return http.Response(jsonEncode({'success': true, 'code': 'STOP_DEPARTED'}), 200);
        }
        if (request.url.path.endsWith('skip-requests')) {
          return http.Response(jsonEncode({'success': true, 'requests': []}), 200);
        }
        if (request.url.path.endsWith('terms')) {
          return http.Response(jsonEncode({'terms': 'ok'}), 200);
        }
        return http.Response(jsonEncode({'success': true}), 200);
      });

      final apis = AllApis(httpClient: mockClient);
      await apis.confirmArrival('tok', 500, 30.08, 31.28, plannedTripDetailId: 102);
      await apis.departStop('tok', plannedTripId: 500, plannedTripDetailId: 102, requestId: 'req-abc');
      await apis.getSkipRequests('tok', 500);
      await apis.withdrawSkipRequest('tok', 91);
      await apis.acknowledgeSkipRequest('tok', 91);
      await apis.getTerms();

      expect(capturedRequests.length, 6);
      for (final req in capturedRequests) {
        expect(
          req.headers[AllApis.clientCapabilitiesHeader],
          AllApis.clientCapabilitiesValue,
          reason: 'Missing capability header on ${req.url}',
        );
      }

      // Verify ARRIVAL_DETAIL_ID_REQUIRED triggers resync in coordinator
      final coordinator = Dp1StationFlowCoordinator();
      int resyncCount = 0;
      final res = await coordinator.executeConfirmArrival(
        plannedTripId: 500,
        plannedTripDetailId: null,
        lat: 30.08,
        lng: 31.28,
        sendConfirmArrival: ({
          required int plannedTripId,
          required int? plannedTripDetailId,
          required double lat,
          required double lng,
        }) async =>
            {
              'success': false,
              'code': 'ARRIVAL_DETAIL_ID_REQUIRED',
              'message': 'مطلوب تحديد المحطة',
            },
        onResync: () async => resyncCount++,
      );
      expect(res.outcome, ConfirmArrivalOutcome.requiresResync);
      expect(resyncCount, 1);

      // Static source check: no direct http.get/post/delete outside central helper methods in all_apis.dart
      final apiSource = File('lib/connection/all_apis.dart').readAsStringSync();
      final markerIndex = apiSource.indexOf('Future<AuthResponse?> loginViaToken');
      expect(markerIndex, greaterThan(0));
      final methodsPart = apiSource.substring(markerIndex);
      expect(RegExp(r'http\.(get|post|delete)\(').hasMatch(methodsPart), isFalse);
      expect(methodsPart.contains('request.send()'), isFalse);
    });
  });

  group('DP-1 No-Show Countdown & Fresh Evidence Resubmission Widgets', () {
    testWidgets('9. customer_not_present is disabled until no_show_available_at while refusal reasons work immediately', (tester) async {
      final baseNow = DateTime(2026, 11, 18, 10, 0, 0);
      final availableAt = baseNow.add(const Duration(seconds: 45));

      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, __) => MaterialApp(
            locale: const Locale('ar'),
            home: Scaffold(
              body: NoShowBottomSheet(
                passengerName: 'أحمد علي',
                noShowAvailableAt: availableAt,
                nowProvider: () => baseNow,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Countdown shown for customer_not_present and confirm disabled initially
      expect(find.byKey(const ValueKey('no_show_countdown_customer_not_present')), findsOneWidget);
      final confirmBtnFinder = find.byKey(const ValueKey('no_show_confirm_btn'));
      expect(tester.widget<ElevatedButton>(confirmBtnFinder).onPressed, isNull);

      // Tapping disabled customer_not_present keeps confirm disabled
      await tester.tap(find.byKey(const ValueKey('no_show_option_customer_not_present')));
      await tester.pump();
      expect(tester.widget<ElevatedButton>(confirmBtnFinder).onPressed, isNull);

      // Selecting refusal reason (payment_refused) enables confirm immediately
      final paymentRefused = find.byKey(const ValueKey('no_show_option_payment_refused'));
      await tester.ensureVisible(paymentRefused);
      await tester.pump();
      await tester.tap(paymentRefused);
      await tester.pump();
      expect(tester.widget<ElevatedButton>(confirmBtnFinder).onPressed, isNotNull);
    });

    testWidgets('14. Resubmission after rejection starts empty (no photo/GPS), requires fresh capture, and handles SKIP_EVIDENCE_NOT_FRESH', (tester) async {
      int submitCalls = 0;
      String? firstClientReqId;
      String? secondClientReqId;
      int photoCaptureCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SkipStopBottomSheet(
              plannedTripId: 500,
              plannedTripDetailId: 102,
              stopId: 20,
              stopName: 'محطة ب',
              isLastStop: false,
              // Even if old coords were passed, requireFreshEvidence MUST ignore them
              initialLat: 30.08,
              initialLng: 31.28,
              requireFreshEvidence: true,
              onCaptureCameraPhoto: () async {
                photoCaptureCalls++;
                return '/fake/camera/fresh_$photoCaptureCalls.jpg';
              },
              onRefreshGps: () async => Position(
                latitude: 30.0812,
                longitude: 31.2815,
                timestamp: DateTime(2026, 11, 18, 10, 5),
                accuracy: 5.0,
                altitude: 0.0,
                altitudeAccuracy: 0.0,
                heading: 0.0,
                headingAccuracy: 0.0,
                speed: 0.0,
                speedAccuracy: 0.0,
              ),
              onSubmitWithRequestId: ({
                required int plannedTripId,
                int? plannedTripDetailId,
                int? stopId,
                required String reasonCode,
                String? reasonText,
                required double lat,
                required double lng,
                required String photoPath,
                required String clientRequestId,
              }) async {
                submitCalls++;
                if (submitCalls == 1) {
                  firstClientReqId = clientRequestId;
                  return {
                    'success': false,
                    'code': 'SKIP_EVIDENCE_NOT_FRESH',
                    'message': 'الصورة مستخدمة مسبقاً. يرجى التقاط صورة جديدة.',
                  };
                }
                secondClientReqId = clientRequestId;
                return {
                  'success': true,
                  'code': 'STOP_SKIP_REQUEST_PENDING',
                };
              },
            ),
          ),
        ),
      );

      // Copy is updated to "إرسال طلب تخطي المحطة"
      expect(find.text('إرسال طلب تخطي المحطة'), findsWidgets);

      final submitBtnFinder = find.byKey(const ValueKey('skip_submit_btn'));
      expect(tester.widget<ElevatedButton>(submitBtnFinder).onPressed, isNull);

      // Select reason + capture photo WITHOUT refreshing GPS -> still disabled because requireFreshEvidence cleared initial GPS
      await tester.tap(find.byKey(const ValueKey('skip_reason_road_closed')));
      await tester.pumpAndSettle();

      final photoBtn = find.byKey(const ValueKey('skip_capture_photo_btn'));
      await tester.ensureVisible(photoBtn);
      await tester.tap(photoBtn);
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(submitBtnFinder).onPressed, isNull);

      // Refresh GPS -> submit becomes enabled
      final gpsBtn = find.byKey(const ValueKey('skip_refresh_gps_btn'));
      await tester.ensureVisible(gpsBtn);
      await tester.tap(gpsBtn);
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(submitBtnFinder).onPressed, isNotNull);

      // First submit returns SKIP_EVIDENCE_NOT_FRESH -> clears photo & shows error banner, disables submit
      await tester.ensureVisible(submitBtnFinder);
      await tester.tap(submitBtnFinder);
      await tester.pumpAndSettle();

      expect(submitCalls, 1);
      expect(find.byKey(const ValueKey('skip_error_banner')), findsOneWidget);
      expect(find.text('الصورة مستخدمة مسبقاً. يرجى التقاط صورة جديدة.'), findsOneWidget);
      expect(tester.widget<ElevatedButton>(submitBtnFinder).onPressed, isNull);

      // Capture a brand new photo -> submit re-enables with a new client_request_id
      await tester.ensureVisible(photoBtn);
      await tester.tap(photoBtn);
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(submitBtnFinder).onPressed, isNotNull);

      await tester.ensureVisible(submitBtnFinder);
      await tester.tap(submitBtnFinder);
      await tester.pumpAndSettle();

      expect(submitCalls, 2);
      expect(firstClientReqId, isNotNull);
      expect(secondClientReqId, isNotNull);
      expect(secondClientReqId, isNot(equals(firstClientReqId)));
    });
  });
}
