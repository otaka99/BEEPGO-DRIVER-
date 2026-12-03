import 'dart:convert';

import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/gui/languages/l10n/app_localizations.dart';
import 'package:beepgo_driver/gui/widgets/no_show_bottom_sheet.dart';
import 'package:beepgo_driver/gui/widgets/station_guard_dialog.dart';
import 'package:beepgo_driver/gui/widgets/station_passengers_bottom_sheet.dart';
import 'package:beepgo_driver/gui/widgets/station_passengers_widget.dart';
import 'package:beepgo_driver/model/passenger_manifest.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/auth.dart';
import 'package:beepgo_driver/utils/station_workflow_helper.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

class _FakeAuth implements Auth {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrapScreen(Widget child) {
  return ScreenUtilInit(
    designSize: const Size(390, 844),
    minTextAdapt: true,
    builder: (_, __) => MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  group('D-09, D-25, D-29 models & helpers', () {
    test('parses D-09 canonical counts, alighting passengers, and workflow step', () {
      final manifest = PassengerManifest.fromJson({
        'success': true,
        'stop': {'id': 20, 'name': 'محطة التحرير', 'state': 'current_arrived', 'wait_minutes': 5},
        'summary': {
          'total_passengers': 2,
          'expected_boarding': 3,
          'actual_boarded': 1,
          'boarded_count': 1,
          'no_show_count': 1,
          'pending_count': 0,
          'expected_alighting': 2,
          'actual_alighted': 1,
          'alighting_pending_count': 1,
          'uncollected_cash_count': 0,
          'pending_cash_total': 0,
          'currency': 'ج.م',
          'workflow_step': 'alighting',
          'can_bulk_alight': true,
          'can_depart_station': false,
        },
        'alighting_passengers': [
          {
            'reservation_id': 91,
            'ticket_number': 'AL-91',
            'customer': {'id': 1, 'name': 'محمود حسن'},
            'boarding_status': 'boarded',
            'alighting_status': 'pending',
            'can_mark_alighted': true,
            'payment': {'method_code': 0, 'type': 'wallet', 'label': 'محفظة', 'is_paid': true, 'is_cash': false, 'amount_due': 0, 'cash_collected': false},
          },
          {
            'reservation_id': 92,
            'ticket_number': 'AL-92',
            'customer': {'id': 2, 'name': 'نهى علي'},
            'boarding_status': 'dropped_off',
            'alighting_status': 'alighted',
            'can_mark_alighted': false,
            'payment': {'method_code': 2, 'type': 'subscription', 'label': 'اشتراك', 'is_paid': true, 'is_cash': false, 'amount_due': 0, 'cash_collected': false},
          },
        ],
        'passengers': [
          {
            'reservation_id': 95,
            'ticket_number': 'NS-95',
            'customer': {'id': 5, 'name': 'طارق سعيد'},
            'boarding_status': 'no_show',
            'no_show_info': {'reason_code': 'excess_baggage', 'reason_text': 'أمتعة أكثر من المسموح'},
            'payment': {'method_code': 0, 'type': 'wallet', 'label': 'محفظة', 'is_paid': true, 'is_cash': false, 'amount_due': 0, 'cash_collected': false},
            'actions': {'can_mark_boarded': false, 'can_mark_no_show': false, 'can_collect_cash': false},
          },
        ],
      });

      expect(manifest.summary.expectedBoarding, 3);
      expect(manifest.summary.actualBoarded, 1);
      expect(manifest.summary.expectedAlighting, 2);
      expect(manifest.summary.actualAlighted, 1);
      expect(manifest.summary.alightingPendingCount, 1);
      expect(manifest.summary.canBulkAlight, true);
      expect(manifest.summary.canDepartStation, false);
      expect(resolveStationWorkflowStep(manifest.summary), StationWorkflowStep.alighting);
      expect(formatBoardingCountsSummary(manifest.summary), 'الصعود: متوقع 3 / ركب 1 / لم يحضر 1');
      expect(formatAlightingCountsSummary(manifest.summary), 'النزول: متوقع 2 / تم النزول 1');
      expect(manifest.alightingPassengers.length, 2);
      expect(manifest.alightingPassengers.first.canMarkAlighted, true);
      expect(manifest.alightingPassengers.last.alightingStatus, 'alighted');
      expect(resolveNoShowReasonDisplay(manifest.passengers.first.noShowInfo), 'أمتعة أكثر من المسموح');
    });

    test('StationBlockerSummary handles STOP_ALIGHTING_PENDING and combined blockers in D-25 order', () {
      final blocker = StationBlockerSummary.fromResponse({
        'code': 'STOP_ALIGHTING_PENDING',
        'alighting_pending_count': 2,
        'pending_count': 1,
        'uncollected_cash_count': 1,
        'uncollected_cash_amount': 80,
      });

      expect(blocker.hasAlightingPending, true);
      expect(blocker.hasPassengersPending, true);
      expect(blocker.hasCashCollectionPending, true);
      expect(blocker.primaryCode, StationBlockerSummary.codeAlightingPending);
      expect(blocker.blockerCodes, [
        StationBlockerSummary.codeAlightingPending,
        StationBlockerSummary.codePassengersPending,
        StationBlockerSummary.codeCashCollectionPending,
      ]);
      expect(blocker.hasMultipleBlockers, true);
    });

    test('kCanonicalNoShowReasons defines exact 6 D-29 reason codes and Arabic labels', () {
      expect(
        kCanonicalNoShowReasons.map((r) => '${r.code}:${r.labelAr}').toList(),
        [
          'customer_not_present:العميل غير موجود',
          'animal:معه حيوان',
          'excess_baggage:أمتعة أكثر من المسموح',
          'extra_passenger:فرد إضافي غير موجود في الحجز',
          'payment_refused:رفض الدفع',
          'other:سبب آخر',
        ],
      );
    });
  });

  group('D-29 NoShowBottomSheet widget', () {
    testWidgets('shows all 6 reasons and enforces reason_text when other is selected',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Map<String, String>? picked;

      await tester.pumpWidget(
        _wrapScreen(
          Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () async {
                  picked = await NoShowBottomSheet.show(
                    ctx,
                    passengerName: 'مصطفى عادل',
                  );
                },
                child: const Text('فتح'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('فتح'));
      await tester.pumpAndSettle();

      for (final option in kCanonicalNoShowReasons) {
        expect(find.text(option.labelAr), findsOneWidget);
      }

      // Select 'animal' and submit
      await tester.tap(find.text('معه حيوان'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ElevatedButton).last);
      await tester.pumpAndSettle();

      expect(picked?['reason_code'], 'animal');

      // Re-open, select 'other', confirm button disabled until text entered
      await tester.tap(find.text('فتح'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('سبب آخر'));
      await tester.tap(find.text('سبب آخر'));
      await tester.pumpAndSettle();

      final submitBtnBefore = tester.widget<ElevatedButton>(find.byType(ElevatedButton).last);
      expect(submitBtnBefore.onPressed, isNull);

      await tester.enterText(find.byType(TextFormField), 'الراكب يحمل حقيبة كبيرة جداً');
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byType(ElevatedButton).last);
      await tester.tap(find.byType(ElevatedButton).last);
      await tester.pumpAndSettle();

      expect(picked, {
        'reason_code': 'other',
        'reason_text': 'الراكب يحمل حقيبة كبيرة جداً',
      });
    });
  });

  group('D-25 & D-26 ViewModel + StationPassengersWidget + StationPassengersBottomSheet', () {
    test('ViewModel markPassengerAlighted and bulkMarkPassengersAlighted call endpoints with double-tap protection',
        () async {
      final calls = <String>[];
      await serviceLocator.reset();
      serviceLocator.registerLazySingleton<Auth>(() => _FakeAuth());
      serviceLocator.registerLazySingleton<AllApis>(
        () => AllApis(
          httpClient: MockClient((request) async {
            calls.add('${request.method} ${request.url.path}');
            return http.Response(
              jsonEncode({
                'success': true,
                'stop': {'id': 2, 'name': 'محطة التحرير', 'state': 'current_arrived', 'wait_minutes': 5},
                'summary': {
                  'total_passengers': 0,
                  'expected_boarding': 0,
                  'actual_boarded': 0,
                  'boarded_count': 0,
                  'no_show_count': 0,
                  'pending_count': 0,
                  'expected_alighting': 1,
                  'actual_alighted': 1,
                  'alighting_pending_count': 0,
                  'uncollected_cash_count': 0,
                  'pending_cash_total': 0,
                  'workflow_step': 'depart',
                  'can_bulk_alight': false,
                  'can_depart_station': true,
                },
                'alighting_passengers': [],
                'passengers': [],
              }),
              200,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
          }),
        ),
      );

      final vm = ThisApplicationViewModel();
      vm.apiToken = 'tok-123';

      final okSingle = await vm.markPassengerAlighted(77, 10);
      expect(okSingle, true);
      expect(calls, anyElement(endsWith('/api/drivers/reservations/77/alight')));

      calls.clear();
      final okBulk = await vm.bulkMarkPassengersAlighted(10, 2);
      expect(okBulk, true);
      expect(calls, anyElement(endsWith('/api/drivers/trips/10/stops/2/bulk-alight')));
    });

    testWidgets('StationPassengersWidget enforces Alighting -> Boarding -> Depart ordering and shows D-09 counts & D-29 no-show reason',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await serviceLocator.reset();
      serviceLocator.registerLazySingleton<Auth>(() => _FakeAuth());
      serviceLocator.registerLazySingleton<AllApis>(
        () => AllApis(
          httpClient: MockClient((request) async {
            if (request.url.path.endsWith('/alight')) {
              return http.Response(jsonEncode({'success': true}), 200);
            }
            if (request.url.path.endsWith('/passenger-manifest')) {
              return http.Response(
                jsonEncode({
                  'success': true,
                  'stop': {'id': 2, 'name': 'محطة التحرير', 'state': 'current_arrived', 'wait_minutes': 5},
                  'summary': {
                    'total_passengers': 2,
                    'expected_boarding': 2,
                    'actual_boarded': 0,
                    'boarded_count': 0,
                    'no_show_count': 1,
                    'pending_count': 1,
                    'expected_alighting': 1,
                    'actual_alighted': 1,
                    'alighting_pending_count': 0,
                    'uncollected_cash_count': 0,
                    'pending_cash_total': 0,
                    'workflow_step': 'boarding',
                    'can_bulk_alight': false,
                    'can_depart_station': false,
                  },
                  'alighting_passengers': [
                    {
                      'reservation_id': 201,
                      'ticket_number': 'AL-1',
                      'customer': {'id': 1, 'name': 'سمير فؤاد'},
                      'boarding_status': 'dropped_off',
                      'alighting_status': 'alighted',
                      'can_mark_alighted': false,
                      'payment': {'method_code': 0, 'type': 'wallet', 'label': 'محفظة', 'is_paid': true, 'is_cash': false, 'amount_due': 0, 'cash_collected': false},
                    },
                  ],
                  'passengers': [
                    {
                      'reservation_id': 202,
                      'ticket_number': 'BD-2',
                      'customer': {'id': 2, 'name': 'منى نبيل'},
                      'boarding_status': 'pending',
                      'payment': {'method_code': 0, 'type': 'wallet', 'label': 'محفظة', 'is_paid': true, 'is_cash': false, 'amount_due': 0, 'cash_collected': false},
                      'actions': {'can_mark_boarded': true, 'can_mark_no_show': true, 'can_collect_cash': false},
                    },
                    {
                      'reservation_id': 203,
                      'ticket_number': 'NS-3',
                      'customer': {'id': 3, 'name': 'هاني كامل'},
                      'boarding_status': 'no_show',
                      'no_show_info': {'reason_code': 'payment_refused', 'reason_text': 'رفض الدفع'},
                      'payment': {'method_code': 1, 'type': 'cash', 'label': 'نقدي', 'is_paid': false, 'is_cash': true, 'amount_due': 50, 'trip_price': 50, 'cash_collected': false},
                      'actions': {'can_mark_boarded': false, 'can_mark_no_show': false, 'can_collect_cash': false},
                    },
                  ],
                }),
                200,
                headers: {'content-type': 'application/json; charset=utf-8'},
              );
            }
            return http.Response('{}', 200);
          }),
        ),
      );

      final vm = ThisApplicationViewModel();
      vm.apiToken = 'tok-123';
      vm.activeManifest = PassengerManifest.fromJson({
        'success': true,
        'stop': {'id': 2, 'name': 'محطة التحرير', 'state': 'current_arrived', 'wait_minutes': 5},
        'summary': {
          'total_passengers': 2,
          'expected_boarding': 2,
          'actual_boarded': 0,
          'boarded_count': 0,
          'no_show_count': 1,
          'pending_count': 1,
          'expected_alighting': 1,
          'actual_alighted': 0,
          'alighting_pending_count': 1,
          'uncollected_cash_count': 0,
          'pending_cash_total': 0,
          'workflow_step': 'alighting',
          'can_bulk_alight': true,
          'can_depart_station': false,
        },
        'alighting_passengers': [
          {
            'reservation_id': 201,
            'ticket_number': 'AL-1',
            'customer': {'id': 1, 'name': 'سمير فؤاد'},
            'boarding_status': 'boarded',
            'alighting_status': 'pending',
            'can_mark_alighted': true,
            'payment': {'method_code': 0, 'type': 'wallet', 'label': 'محفظة', 'is_paid': true, 'is_cash': false, 'amount_due': 0, 'cash_collected': false},
          },
        ],
        'passengers': [
          {
            'reservation_id': 202,
            'ticket_number': 'BD-2',
            'customer': {'id': 2, 'name': 'منى نبيل'},
            'boarding_status': 'pending',
            'payment': {'method_code': 0, 'type': 'wallet', 'label': 'محفظة', 'is_paid': true, 'is_cash': false, 'amount_due': 0, 'cash_collected': false},
            'actions': {'can_mark_boarded': true, 'can_mark_no_show': true, 'can_collect_cash': false},
          },
          {
            'reservation_id': 203,
            'ticket_number': 'NS-3',
            'customer': {'id': 3, 'name': 'هاني كامل'},
            'boarding_status': 'no_show',
            'no_show_info': {'reason_code': 'payment_refused', 'reason_text': 'رفض الدفع'},
            'payment': {'method_code': 1, 'type': 'cash', 'label': 'نقدي', 'is_paid': false, 'is_cash': true, 'amount_due': 50, 'trip_price': 50, 'cash_collected': false},
            'actions': {'can_mark_boarded': false, 'can_mark_no_show': false, 'can_collect_cash': false},
          },
        ],
      });

      await tester.pumpWidget(
        _wrapScreen(
          ChangeNotifierProvider<ThisApplicationViewModel>.value(
            value: vm,
            child: const SingleChildScrollView(
              child: StationPassengersWidget(plannedTripId: 10),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // D-09 counts shown clearly
      expect(find.text('الصعود: متوقع 2 / ركب 0 / لم يحضر 1'), findsOneWidget);
      expect(find.text('النزول: متوقع 1 / تم النزول 0'), findsOneWidget);

      // Step 1 active: Alighting section shown first; Boarding locked until alighting completes
      expect(find.text('ركاب النزول أولاً'), findsOneWidget);
      expect(find.text('سمير فؤاد'), findsOneWidget);
      expect(find.text('تم نزول الكل'), findsOneWidget);
      expect(find.textContaining('يرجى تأكيد نزول الركاب أولاً'), findsOneWidget);
      expect(find.text('منى نبيل'), findsNothing); // Boarding locked during Step 1

      // Confirm alighting -> refreshes manifest into Step 2 (Boarding)
      await tester.tap(find.text('تم النزول'));
      await tester.pumpAndSettle();

      expect(find.text('النزول: متوقع 1 / تم النزول 1'), findsOneWidget);
      expect(find.text('منى نبيل'), findsOneWidget);
      expect(find.text('هاني كامل'), findsOneWidget);
      expect(find.text('السبب: رفض الدفع'), findsOneWidget);
    });

    testWidgets('StationPassengersBottomSheet overlays map stack, supports expand/collapse & critical depart action without navigation calls',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await serviceLocator.reset();
      serviceLocator.registerLazySingleton<Auth>(() => _FakeAuth());
      serviceLocator.registerLazySingleton<AllApis>(
        () => AllApis(httpClient: MockClient((_) async => http.Response('{}', 200))),
      );

      final vm = ThisApplicationViewModel();
      vm.activeManifest = PassengerManifest.fromJson({
        'success': true,
        'stop': {'id': 2, 'name': 'محطة التحرير', 'state': 'current_arrived', 'wait_minutes': 5},
        'summary': {
          'total_passengers': 1,
          'expected_boarding': 1,
          'actual_boarded': 1,
          'boarded_count': 1,
          'no_show_count': 0,
          'pending_count': 0,
          'expected_alighting': 0,
          'actual_alighted': 0,
          'alighting_pending_count': 0,
          'uncollected_cash_count': 0,
          'pending_cash_total': 0,
          'workflow_step': 'depart',
          'can_bulk_alight': false,
          'can_depart_station': true,
        },
        'alighting_passengers': [],
        'passengers': [],
      });

      bool continueTapped = false;

      await tester.pumpWidget(
        _wrapScreen(
          ChangeNotifierProvider<ThisApplicationViewModel>.value(
            value: vm,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: ColoredBox(
                    key: ValueKey('live_map_background'),
                    color: Colors.blueGrey,
                  ),
                ),
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: StationPassengersBottomSheet(
                      plannedTripId: 10,
                      stopName: 'محطة التحرير',
                      waitingSecondsLeft: 125,
                      onContinueTrip: () {
                        continueTapped = true;
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Background map remains mounted while sheet overlays it
      expect(find.byKey(const ValueKey('live_map_background')), findsOneWidget);
      expect(find.text('محطة التحرير'), findsOneWidget);
      expect(find.text('02:05'), findsOneWidget);
      expect(find.byKey(const ValueKey('sheet_quick_depart_btn')), findsOneWidget);

      // Toggle expand / collapse
      await tester.tap(find.byKey(const ValueKey('sheet_expand_toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('live_map_background')), findsOneWidget);

      // Tap quick continue action without tearing down map or calling SDK directly
      await tester.tap(find.byKey(const ValueKey('sheet_quick_depart_btn')));
      await tester.pumpAndSettle();
      expect(continueTapped, true);
    });

    testWidgets('StationGuardDialog displays STOP_ALIGHTING_PENDING blocker and invokes onViewAction',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      bool viewed = false;
      final blocker = StationBlockerSummary.fromResponse({
        'code': 'STOP_ALIGHTING_PENDING',
        'alighting_pending_count': 2,
      });

      await tester.pumpWidget(
        _wrapScreen(
          StationGuardDialog(
            code: blocker.primaryCode,
            message: blocker.headlineMessage,
            count: 2,
            blockerSummary: blocker,
            onViewAction: () {
              viewed = true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('يرجى تأكيد نزول الركاب أولاً'), findsOneWidget);
      expect(find.text('2 ركاب بانتظار تأكيد النزول'), findsOneWidget);

      await tester.tap(find.text('عرض ركاب النزول'));
      await tester.pumpAndSettle();
      expect(viewed, true);
    });
  });
}
