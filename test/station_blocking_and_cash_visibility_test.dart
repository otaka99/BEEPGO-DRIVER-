import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/gui/languages/l10n/app_localizations.dart';
import 'package:beepgo_driver/gui/widgets/station_guard_dialog.dart';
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

Widget _wrapWithScreenUtil(Widget child, {Locale locale = const Locale('ar')}) {
  return ScreenUtilInit(
    designSize: const Size(390, 844),
    minTextAdapt: true,
    builder: (_, __) => MaterialApp(
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  group('D-18 AllApis confirmArrival structured error preservation', () {
    test('preserves 422 STOP_PASSENGERS_PENDING and dual blocker body via ApiException', () async {
      final client = MockClient((request) async {
        expect(request.url.path, endsWith('/api/planned-trips/confirm-arrival'));
        return http.Response(
          jsonEncode({
            'success': false,
            'code': 'STOP_PASSENGERS_PENDING',
            'message': 'لا يمكن التحرك قبل إنهاء حالة جميع الركاب في هذه المحطة، ويوجد تحصيل نقدي لم يتم تأكيده بعد',
            'pending_count': 2,
            'uncollected_cash_count': 1,
            'uncollected_cash_amount': 75,
            'blocker_codes': [
              'STOP_PASSENGERS_PENDING',
              'STOP_CASH_COLLECTION_PENDING',
            ],
            'blocker_reasons': [
              {
                'code': 'STOP_PASSENGERS_PENDING',
                'message': 'لا يمكن التحرك قبل إنهاء حالة جميع الركاب في هذه المحطة',
                'count': 2,
              },
              {
                'code': 'STOP_CASH_COLLECTION_PENDING',
                'message': 'يوجد تحصيل نقدي لم يتم تأكيده بعد',
                'count': 1,
                'amount': 75,
              },
            ],
          }),
          422,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final api = AllApis(httpClient: client);
      expect(
        () => api.confirmArrival('tok', 10, 30.0, 31.0),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 422)
              .having((e) => e.code, 'code', 'STOP_PASSENGERS_PENDING')
              .having((e) => e.body['blocker_codes'], 'blocker_codes', [
                'STOP_PASSENGERS_PENDING',
                'STOP_CASH_COLLECTION_PENDING',
              ]),
        ),
      );
    });

    test('preserves 401/403/404 status codes and transport 408/503 distinctions', () async {
      final client403 = MockClient((_) async => http.Response(
            jsonEncode({'success': false, 'message': 'Unauthorized trip'}),
            403,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ));
      await expectLater(
        () => AllApis(httpClient: client403).confirmArrival('tok', 10, 30.0, 31.0),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 403)
              .having((e) => e.message, 'message', 'Unauthorized trip'),
        ),
      );

      final client401 = MockClient((_) async => http.Response(
            jsonEncode({'message': 'Unauthenticated.'}),
            401,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ));
      await expectLater(
        () => AllApis(httpClient: client401).confirmArrival('tok', 10, 30.0, 31.0),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401)),
      );

      final client404 = MockClient((_) async => http.Response(
            jsonEncode({'message': 'Trip not found'}),
            404,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ));
      await expectLater(
        () => AllApis(httpClient: client404).confirmArrival('tok', 10, 30.0, 31.0),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 404)),
      );

      final timeoutClient = MockClient((_) async => throw TimeoutException('slow'));
      await expectLater(
        () => AllApis(httpClient: timeoutClient).confirmArrival('tok', 10, 30.0, 31.0),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 408)
              .having((e) => e.code, 'code', 'TIMEOUT'),
        ),
      );

      final socketClient = MockClient((_) async => throw const SocketException('offline'));
      await expectLater(
        () => AllApis(httpClient: socketClient).confirmArrival('tok', 10, 30.0, 31.0),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 503)
              .having((e) => e.code, 'code', 'NETWORK_ERROR'),
        ),
      );
    });
  });

  group('D-18 StationBlockerSummary & StationGuardDialog', () {
    test('parses single and dual blocker states accurately', () {
      final dual = StationBlockerSummary.fromResponse({
        'code': 'STOP_PASSENGERS_PENDING',
        'pending_count': 2,
        'uncollected_cash_count': 1,
        'uncollected_cash_amount': 75,
        'blocker_codes': ['STOP_PASSENGERS_PENDING', 'STOP_CASH_COLLECTION_PENDING'],
      });

      expect(dual.isStopBlocker, isTrue);
      expect(dual.hasPassengersPending, isTrue);
      expect(dual.hasCashCollectionPending, isTrue);
      expect(dual.reasons.length, 2);
      expect(
        dual.reasons.map((r) => r.message),
        containsAll([
          'لا يمكن التحرك قبل إنهاء حالة جميع الركاب في هذه المحطة',
          'يوجد تحصيل نقدي لم يتم تأكيده بعد',
        ]),
      );

      final early = StationBlockerSummary.fromResponse({
        'code': 'STOP_EARLY_ARRIVAL',
        'message': 'لا يمكن تأكيد الوصول قبل الموعد المحدد للمحطة',
      });
      expect(early.isStopBlocker, isFalse);
      expect(early.headlineMessage, 'لا يمكن تأكيد الوصول قبل الموعد المحدد للمحطة');
    });

    testWidgets('StationGuardDialog renders both passenger and cash blocker messages when both apply',
        (WidgetTester tester) async {
      final dual = StationBlockerSummary.fromResponse({
        'code': 'STOP_PASSENGERS_PENDING',
        'pending_count': 2,
        'uncollected_cash_count': 1,
        'uncollected_cash_amount': 75,
        'blocker_codes': ['STOP_PASSENGERS_PENDING', 'STOP_CASH_COLLECTION_PENDING'],
      });

      await tester.pumpWidget(_wrapWithScreenUtil(
        StationGuardDialog(
          code: dual.primaryCode,
          message: dual.headlineMessage,
          blockerSummary: dual,
          onViewAction: () {},
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('لا يمكن التحرك قبل إنهاء حالة جميع الركاب في هذه المحطة'), findsOneWidget);
      expect(find.text('يوجد تحصيل نقدي لم يتم تأكيده بعد'), findsOneWidget);
      expect(find.text('1 ركاب — 75 ج.م'), findsOneWidget);
    });
  });

  group('D-06 PassengerManifest cash & payment visibility', () {
    test('formats payment badges and excludes no_show/collected/non-cash from pendingCashTotal', () {
      final manifest = PassengerManifest.fromJson({
        'success': true,
        'stop': {'id': 1, 'name': 'محطة التحرير', 'state': 'current_arrived', 'wait_minutes': 5},
        'summary': {
          'total_passengers': 5,
          'boarded_count': 2,
          'no_show_count': 1,
          'pending_count': 2,
          'uncollected_cash_count': 1,
          'can_depart_station': false,
        },
        'passengers': [
          {
            'reservation_id': 1,
            'ticket_number': '101',
            'customer': {'id': 1, 'name': 'أحمد علي'},
            'boarding_status': 'boarded',
            'payment': {
              'method_code': 1,
              'type': 'cash',
              'label': 'نقدي',
              'is_paid': false,
              'is_cash': true,
              'amount_due': 75,
              'trip_price': 75,
              'cash_collected': false,
            },
            'actions': {'can_mark_boarded': false, 'can_mark_no_show': false, 'can_collect_cash': true},
          },
          {
            'reservation_id': 2,
            'ticket_number': '102',
            'customer': {'id': 2, 'name': 'سارة محمد'},
            'boarding_status': 'boarded',
            'payment': {
              'method_code': 1,
              'type': 'cash',
              'label': 'نقدي',
              'is_paid': true,
              'is_cash': true,
              'amount_due': 0,
              'trip_price': 60,
              'cash_collected_amount': 60,
              'cash_collected': true,
            },
            'actions': {'can_mark_boarded': false, 'can_mark_no_show': false, 'can_collect_cash': false},
          },
          {
            'reservation_id': 3,
            'ticket_number': '103',
            'customer': {'id': 3, 'name': 'كريم طارق'},
            'boarding_status': 'no_show',
            'payment': {
              'method_code': 1,
              'type': 'cash',
              'label': 'نقدي',
              'is_paid': false,
              'is_cash': true,
              'amount_due': 50,
              'trip_price': 50,
              'cash_collected': false,
            },
            'actions': {'can_mark_boarded': false, 'can_mark_no_show': false, 'can_collect_cash': false},
          },
          {
            'reservation_id': 4,
            'ticket_number': '104',
            'customer': {'id': 4, 'name': 'ندى خالد'},
            'boarding_status': 'pending',
            'payment': {
              'method_code': 2,
              'type': 'subscription',
              'label': 'اشتراك',
              'is_paid': true,
              'is_cash': false,
              'amount_due': 0,
              'cash_collected': false,
            },
            'actions': {'can_mark_boarded': true, 'can_mark_no_show': true, 'can_collect_cash': false},
          },
          {
            'reservation_id': 5,
            'ticket_number': '105',
            'customer': {'id': 5, 'name': 'عمرو سامي'},
            'boarding_status': 'pending',
            'payment': {
              'method_code': 0,
              'type': 'wallet',
              'label': 'محفظة',
              'is_paid': true,
              'is_cash': false,
              'amount_due': 0,
              'cash_collected': false,
            },
            'actions': {'can_mark_boarded': true, 'can_mark_no_show': true, 'can_collect_cash': false},
          },
        ],
      });

      // Fallback when summary omitted pending_cash_total excludes no_show (50), collected cash, subscription, wallet
      expect(manifest.summary.pendingCashTotal, 75.0);
      expect(formatStationPendingCashBanner(manifest.summary.pendingCashTotal), 'المطلوب تحصيله نقدًا في هذه المحطة: 75 ج.م');
      expect(formatPaymentBadgeLabel(manifest.passengers[0].payment), 'نقدي — 75 ج.م');
      expect(formatPaymentBadgeLabel(manifest.passengers[1].payment), 'نقدي — تم التحصيل (60 ج.م)');
      expect(formatPaymentBadgeLabel(manifest.passengers[3].payment), 'اشتراك');
      expect(formatPaymentBadgeLabel(manifest.passengers[4].payment), 'محفظة');
    });

    testWidgets('StationPassengersWidget shows pending cash banner, cash badge amount, and dual blocker footer',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await serviceLocator.reset();
      serviceLocator.registerLazySingleton<Auth>(() => _FakeAuth());
      serviceLocator.registerLazySingleton<AllApis>(
        () => AllApis(
          httpClient: MockClient((_) async => http.Response('{}', 200)),
        ),
      );

      final vm = ThisApplicationViewModel();
      vm.activeManifest = PassengerManifest.fromJson({
        'success': true,
        'stop': {'id': 1, 'name': 'محطة التحرير', 'state': 'current_arrived', 'wait_minutes': 5},
        'summary': {
          'total_passengers': 3,
          'boarded_count': 1,
          'no_show_count': 0,
          'pending_count': 1,
          'uncollected_cash_count': 1,
          'pending_cash_total': 75,
          'currency': 'ج.م',
          'can_depart_station': false,
        },
        'passengers': [
          {
            'reservation_id': 11,
            'ticket_number': 'A11',
            'customer': {'id': 1, 'name': 'أحمد علي'},
            'boarding_status': 'boarded',
            'payment': {
              'method_code': 1,
              'type': 'cash',
              'label': 'نقدي',
              'is_paid': false,
              'is_cash': true,
              'amount_due': 75,
              'trip_price': 75,
              'cash_collected': false,
            },
            'actions': {'can_mark_boarded': false, 'can_mark_no_show': false, 'can_collect_cash': true},
          },
          {
            'reservation_id': 12,
            'ticket_number': 'A12',
            'customer': {'id': 2, 'name': 'ندى خالد'},
            'boarding_status': 'pending',
            'payment': {
              'method_code': 2,
              'type': 'subscription',
              'label': 'اشتراك',
              'is_paid': true,
              'is_cash': false,
              'amount_due': 0,
              'cash_collected': false,
            },
            'actions': {'can_mark_boarded': true, 'can_mark_no_show': true, 'can_collect_cash': false},
          },
          {
            'reservation_id': 13,
            'ticket_number': 'A13',
            'customer': {'id': 3, 'name': 'سيف الدين'},
            'boarding_status': 'boarded',
            'payment': {
              'method_code': 3,
              'type': 'card',
              'label': 'بطاقة',
              'is_paid': true,
              'is_cash': false,
              'amount_due': 0,
              'cash_collected': false,
            },
            'actions': {'can_mark_boarded': false, 'can_mark_no_show': false, 'can_collect_cash': false},
          },
        ],
      });

      await tester.pumpWidget(_wrapWithScreenUtil(
        ChangeNotifierProvider<ThisApplicationViewModel>.value(
          value: vm,
          child: const StationPassengersWidget(plannedTripId: 99),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('المطلوب تحصيله نقدًا في هذه المحطة: 75 ج.م'), findsOneWidget);
      expect(find.text('نقدي — 75 ج.م'), findsOneWidget);
      expect(find.text('اشتراك'), findsOneWidget);
      expect(find.text('مدفوع إلكترونيًا'), findsOneWidget);
      expect(find.text('لا يمكن التحرك قبل إنهاء حالة جميع الركاب في هذه المحطة'), findsOneWidget);
      expect(find.text('يوجد تحصيل نقدي لم يتم تأكيده بعد'), findsOneWidget);
      expect(find.text('تأكيد التحصيل (75 ج.م)'), findsOneWidget);
    });
  });
}
