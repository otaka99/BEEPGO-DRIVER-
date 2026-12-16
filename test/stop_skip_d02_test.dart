import 'package:beepgo_driver/gui/widgets/skip_stop_bottom_sheet.dart';
import 'package:beepgo_driver/model/stop.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/model/trip_details.dart';
import 'package:beepgo_driver/model/trip_lifecycle.dart';
import 'package:beepgo_driver/utils/navigation_perf_metrics.dart';
import 'package:beepgo_driver/utils/stop_progression_helper.dart';
import 'package:beepgo_driver/utils/stop_skip_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

TripDetails _detail({
  required int id,
  required int stopId,
  required String name,
  required double lat,
  required double lng,
  String? plannedTs,
  String? actualTs,
  bool isSkipped = false,
  String? skippedAt,
  String? skipReasonCode,
}) {
  return TripDetails(
    id: id,
    stopId: stopId,
    plannedTimeStamp: plannedTs ?? '10:00:00',
    actualTimestamp: actualTs,
    isSkipped: isSkipped,
    skippedAt: skippedAt,
    skipReasonCode: skipReasonCode,
    stop: Stop(
      id: stopId,
      name: name,
      lat: lat.toString(),
      lng: lng.toString(),
    ),
  );
}

Trip _tripWithDetails(
  List<TripDetails> details, {
  TripLifecycle? lifecycle,
  DateTime? endedAt,
}) {
  return Trip(
    id: 77,
    plannedDate: '2026-11-12',
    startedAt: DateTime(2026, 11, 12, 9, 0),
    movementStartedAt: DateTime(2026, 11, 12, 9, 5),
    endedAt: endedAt,
    plannedTripDetail: details,
    lifecycle: lifecycle,
  );
}

void main() {
  group('D-02 TripDetails & TripLifecycle separation', () {
    test('parses skipped stop metadata without conflating actualTimestamp', () {
      final json = {
        'id': 11,
        'stop_id': 202,
        'trip_id': 77,
        'planned_timestamp': '10:15:00',
        'actual_timestamp': null,
        'is_skipped': true,
        'skipped_at': '2026-11-12 10:20:00',
        'skip_reason_code': 'road_closed',
        'skip_reason_text': null,
        'stop': {'id': 202, 'name': 'Mid Stop', 'lat': '30.06', 'lng': '31.25'},
      };

      final parsed = TripDetails.fromJson(json);
      expect(parsed.isSkipped, isTrue);
      expect(parsed.isArrived, isFalse);
      expect(parsed.isResolved, isTrue);
      expect(parsed.actualTimestamp, isNull);
      expect(parsed.skippedAt, '2026-11-12 10:20:00');
      expect(parsed.skipReasonCode, 'road_closed');
    });

    test('parses final_stop_skipped lifecycle flags', () {
      final lc = TripLifecycle.fromJson({
        'trip_phase': 'final_stop_skipped_requires_operations_review',
        'customer_status_code': 'FINAL_STOP_SKIPPED_REQUIRES_OPERATIONS_REVIEW',
        'final_stop_skipped': true,
        'requires_operations_review': true,
        'skipped_stops_count': 1,
      });

      expect(lc.finalStopSkipped, isTrue);
      expect(lc.requiresOperationsReview, isTrue);
      expect(lc.skippedStopsCount, 1);
      expect(lc.isFinalStopSkippedReview, isTrue);
    });
  });

  group('D-02 StopSkipHelper & StopSkipValidation', () {
    test('exposes canonical 5 D-02 reasons including required-text other', () {
      expect(
        kCanonicalStopSkipReasons.map((r) => r.code).toList(),
        ['road_closed', 'accident', 'access_blocked', 'security_restriction', 'other'],
      );
      expect(StopSkipHelper.findReason('other')?.requiresText, isTrue);
      expect(StopSkipHelper.findReason('road_closed')?.requiresText, isFalse);
    });

    test('validates required reason, conditional text for other, camera photo, and GPS', () {
      expect(
        StopSkipValidation.validate(
          reasonCode: null,
          reasonText: null,
          photoPath: '/tmp/cam.jpg',
          lat: 30.05,
          lng: 31.24,
        ).isValid,
        isFalse,
      );
      expect(
        StopSkipValidation.validate(
          reasonCode: 'other',
          reasonText: '   ',
          photoPath: '/tmp/cam.jpg',
          lat: 30.05,
          lng: 31.24,
        ).isValid,
        isFalse,
      );
      expect(
        StopSkipValidation.validate(
          reasonCode: 'road_closed',
          reasonText: null,
          photoPath: null,
          lat: 30.05,
          lng: 31.24,
        ).isValid,
        isFalse,
      );
      expect(
        StopSkipValidation.validate(
          reasonCode: 'road_closed',
          reasonText: null,
          photoPath: '/tmp/cam.jpg',
          lat: 0.0,
          lng: 0.0,
        ).isValid,
        isFalse,
      );
      expect(
        StopSkipValidation.validate(
          reasonCode: 'other',
          reasonText: 'إغلاق أمني مفاجئ',
          photoPath: '/tmp/cam.jpg',
          lat: 30.05,
          lng: 31.24,
        ).isValid,
        isTrue,
      );
    });
  });

  group('D-02 StopProgressionTracker & SnapshotComparator integration', () {
    test('marks intermediate skipped stop non-returnable and advances to next valid stop', () {
      final tracker = StopProgressionTracker();

      final beforeSkip = _tripWithDetails(
        [
          _detail(id: 1, stopId: 101, name: 'S1', lat: 30.05, lng: 31.24, actualTs: '2026-11-12 09:10:00'),
          _detail(id: 2, stopId: 102, name: 'S2', lat: 30.06, lng: 31.25),
          _detail(id: 3, stopId: 103, name: 'S3', lat: 30.07, lng: 31.26),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          currentStop: {'id': 102, 'name': 'S2', 'lat': 30.06, 'lng': 31.25},
        ),
      );
      final target1 = tracker.recordAndResolve(trip: beforeSkip);
      expect(target1?.stopId, 102);

      final afterSkip = _tripWithDetails(
        [
          _detail(id: 1, stopId: 101, name: 'S1', lat: 30.05, lng: 31.24, actualTs: '2026-11-12 09:10:00'),
          _detail(
            id: 2,
            stopId: 102,
            name: 'S2',
            lat: 30.06,
            lng: 31.25,
            isSkipped: true,
            skippedAt: '2026-11-12 09:20:00',
            skipReasonCode: 'road_closed',
          ),
          _detail(id: 3, stopId: 103, name: 'S3', lat: 30.07, lng: 31.26),
        ],
        lifecycle: TripLifecycle(
          tripPhase: 'moving_between_stops',
          currentStop: {'id': 103, 'name': 'S3', 'lat': 30.07, 'lng': 31.26},
          skippedStopsCount: 1,
        ),
      );

      final target2 = tracker.recordAndResolve(trip: afterSkip);
      expect(target2?.stopId, 103);
      expect(tracker.completedStopIds.contains(102), isTrue);

      // Even if a stale snapshot arrives claiming S2 again, monotonic tracker refuses regression
      final staleCheck = tracker.recordAndResolve(trip: beforeSkip);
      expect(staleCheck?.stopId, isNot(102));

      // Comparator detects skip transition cleanly
      expect(TripSnapshotComparator.hasMeaningfulChange(beforeSkip, afterSkip), isTrue);
    });

    test('final stop skipped resolves to review phase (NOT completed) and stops target routing', () {
      final finalSkippedTrip = _tripWithDetails(
        [
          _detail(id: 1, stopId: 101, name: 'S1', lat: 30.05, lng: 31.24, actualTs: '2026-11-12 09:10:00'),
          _detail(
            id: 2,
            stopId: 102,
            name: 'Final Stop',
            lat: 30.06,
            lng: 31.25,
            isSkipped: true,
            skippedAt: '2026-11-12 09:30:00',
            skipReasonCode: 'security_restriction',
          ),
        ],
      );

      final phase = StopProgressionHelper.effectivePhase(finalSkippedTrip);
      expect(phase, StopSkipHelper.phaseFinalStopSkippedReview);
      expect(phase, isNot('completed'));

      final target = StopProgressionHelper.resolveAuthoritativeTargetStop(finalSkippedTrip);
      expect(target, isNull);
    });
  });

  group('D-02 SkipStopBottomSheet widget', () {
    testWidgets('requires camera photo + reason + conditional other text before enabling submit', (tester) async {
      Map<String, dynamic>? submittedPayload;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SkipStopBottomSheet(
              plannedTripId: 77,
              plannedTripDetailId: 2,
              stopId: 102,
              stopName: 'محطة التحرير',
              isLastStop: true,
              initialLat: 30.059,
              initialLng: 31.249,
              onCaptureCameraPhoto: () async => '/fake/camera/evidence.jpg',
              onSubmit: ({
                required int plannedTripId,
                int? plannedTripDetailId,
                int? stopId,
                required String reasonCode,
                String? reasonText,
                required double lat,
                required double lng,
                required String photoPath,
              }) async {
                submittedPayload = {
                  'planned_trip_id': plannedTripId,
                  'planned_trip_detail_id': plannedTripDetailId,
                  'stop_id': stopId,
                  'reason_code': reasonCode,
                  'reason_text': reasonText,
                  'lat': lat,
                  'lng': lng,
                  'photo_path': photoPath,
                };
                return {'success': true};
              },
            ),
          ),
        ),
      );

      // Final stop warning must appear when isLastStop == true
      expect(find.byKey(const ValueKey('skip_final_stop_warning')), findsOneWidget);

      // Submit disabled initially
      final submitBtnFinder = find.byKey(const ValueKey('skip_submit_btn'));
      expect(tester.widget<ElevatedButton>(submitBtnFinder).onPressed, isNull);

      // Select 'other' -> reveals text field, still disabled until text + photo
      await tester.tap(find.byKey(const ValueKey('skip_reason_other')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('skip_reason_other_input')), findsOneWidget);
      expect(tester.widget<ElevatedButton>(submitBtnFinder).onPressed, isNull);

      // Enter other text -> still disabled until camera photo captured
      await tester.enterText(
        find.byKey(const ValueKey('skip_reason_other_input')),
        'حفر بالطريق الرئيسي',
      );
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(submitBtnFinder).onPressed, isNull);

      // Capture photo via camera-only callback -> submit becomes enabled
      final captureBtnFinder = find.byKey(const ValueKey('skip_capture_photo_btn'));
      await tester.ensureVisible(captureBtnFinder);
      await tester.pumpAndSettle();
      await tester.tap(captureBtnFinder);
      await tester.pumpAndSettle();
      expect(tester.widget<ElevatedButton>(submitBtnFinder).onPressed, isNotNull);

      await tester.ensureVisible(submitBtnFinder);
      await tester.pumpAndSettle();
      await tester.tap(submitBtnFinder);
      await tester.pumpAndSettle();

      expect(submittedPayload, isNotNull);
      expect(submittedPayload!['planned_trip_id'], 77);
      expect(submittedPayload!['reason_code'], 'other');
      expect(submittedPayload!['reason_text'], 'حفر بالطريق الرئيسي');
      expect(submittedPayload!['photo_path'], '/fake/camera/evidence.jpg');
    });
  });
}
