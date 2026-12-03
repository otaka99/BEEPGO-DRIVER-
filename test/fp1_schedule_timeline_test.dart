import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/gui/languages/l10n/app_localizations.dart';
import 'package:beepgo_driver/gui/screens/weekly_schedule_screen.dart';
import 'package:beepgo_driver/gui/widgets/driver_route_timeline_widget.dart';
import 'package:beepgo_driver/model/passenger_by_stop.dart';
import 'package:beepgo_driver/model/route_info.dart';
import 'package:beepgo_driver/model/stop.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/model/trip_details.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/auth.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

Widget _wrapWithScreenUtil(Widget child, {ThisApplicationViewModel? vm}) {
  return ScreenUtilInit(
    designSize: const Size(390, 844),
    minTextAdapt: true,
    builder: (_, __) => MultiProvider(
      providers: [
        ChangeNotifierProvider<ThisApplicationViewModel>(
          create: (_) => vm ?? ThisApplicationViewModel(),
        ),
      ],
      child: MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(body: child),
      ),
    ),
  );
}

class MockAuth implements Auth {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    if (!serviceLocator.isRegistered<Auth>()) {
      serviceLocator.registerLazySingleton<Auth>(() => MockAuth());
    }
    if (!serviceLocator.isRegistered<AllApis>()) {
      serviceLocator.registerLazySingleton<AllApis>(() => AllApis());
    }
  });

  group('WP-G: Weekly Schedule Card at a glance (D-15)', () {
    testWidgets('Weekly card shows line, time, first stop, passenger count at a glance, details on tap', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final trip = Trip(
        id: 701,
        plannedDate: todayStr,
        reservedSeats: 8,
        rawPlateNumber: 'ط ر ق 1234',
        route: RouteInfo(id: 10, name: 'خط المعادي - التجمع'),
        plannedTripDetail: [
          TripDetails(
            id: 1,
            stopId: 101,
            plannedTimeStamp: '07:30:00',
            stop: Stop(id: 101, name: 'محطة ميدان الجزائر'),
          ),
          TripDetails(
            id: 2,
            stopId: 102,
            plannedTimeStamp: '08:15:00',
            stop: Stop(id: 102, name: 'محطة الجامعة الأمريكية'),
          ),
        ],
      );

      final vm = ThisApplicationViewModel();
      vm.myTrips = [trip];

      await tester.pumpWidget(_wrapWithScreenUtil(const WeeklyScheduleScreen(), vm: vm));
      await tester.pumpAndSettle();

      // At a glance verification (D-15):
      // Line is visible
      expect(find.byKey(const Key('weekly_card_line')), findsOneWidget);
      expect(find.text('خط المعادي - التجمع'), findsOneWidget);

      // Start Time is visible
      expect(find.byKey(const Key('weekly_card_time')), findsOneWidget);

      // First stop is visible
      expect(find.byKey(const Key('weekly_card_first_stop')), findsOneWidget);
      expect(find.text('محطة ميدان الجزائر'), findsOneWidget);

      // Passenger count is visible (D-10 privacy: count only)
      expect(find.byKey(const Key('weekly_card_passengers')), findsOneWidget);
      expect(find.descendant(of: find.byKey(const Key('weekly_card_passengers')), matching: find.textContaining('8')), findsOneWidget);

      // Details (Destination, Plate, CTA Button) should NOT be visible when collapsed
      expect(find.text('عرض التفاصيل'), findsNothing);
      expect(find.textContaining('ط ر ق 1234'), findsNothing);

      // Tap card to expand
      await tester.tap(find.byKey(const Key('weekly_card_line')));
      await tester.pumpAndSettle();

      // Expanded verification: CTA button, destination and plate are now visible
      expect(find.text('عرض التفاصيل'), findsOneWidget);
      expect(find.textContaining('ط ر ق 1234'), findsOneWidget);
      expect(find.textContaining('الجامعة الأمريكية'), findsOneWidget);
    });
  });

  group('WP-G: Route Timeline Stop Colours (D-4, D-31)', () {
    testWidgets('Timeline displays blue for arrived, green for boarders, neutral grey for visited, skipped badge', (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final trip = Trip(
        id: 702,
        plannedDate: '2026-11-23',
        passengersByStop: [
          PassengerByStop(stopId: 203, stopName: 'Stop 3', passengersCount: 4),
        ],
        plannedTripDetail: [
          // Stop 0: Visited / departed (Neutral grey)
          TripDetails(
            id: 1,
            stopId: 201,
            plannedTimeStamp: '07:00:00',
            departedAt: '2026-11-23 07:05:00',
            stop: Stop(id: 201, name: 'المحطة الأولى الزائرة'),
          ),
          // Stop 1: Current Arrived Stop (Blue)
          TripDetails(
            id: 2,
            stopId: 202,
            plannedTimeStamp: '07:20:00',
            arrivedAt: '2026-11-23 07:18:00',
            stop: Stop(id: 202, name: 'محطة الوصول الحالية'),
          ),
          // Stop 2: Upcoming with booked boarders (Green marker)
          TripDetails(
            id: 3,
            stopId: 203,
            plannedTimeStamp: '07:40:00',
            stop: Stop(id: 203, name: 'محطة الركاب الحاجزين'),
          ),
          // Stop 3: Skipped Stop (Skipped styling)
          TripDetails(
            id: 4,
            stopId: 204,
            plannedTimeStamp: '08:00:00',
            isSkipped: true,
            skippedAt: '2026-11-23 07:15:00',
            stop: Stop(id: 204, name: 'محطة متخطاة'),
          ),
        ],
      );

      final widget = DriverRouteTimelineWidget(
        trip: trip,
        currentStopIndex: 1,
        tripStatus: 'at_stop',
      );

      await tester.pumpWidget(_wrapWithScreenUtil(widget));
      await tester.pumpAndSettle();

      // Visited stop check icon (Neutral grey)
      expect(find.byIcon(Icons.check), findsOneWidget);

      // Current arrived badge (Blue)
      expect(find.text('وصلت'), findsOneWidget);
      expect(find.byIcon(Icons.location_on), findsOneWidget);

      // Booked boarders badge (Green)
      expect(find.text('4 ركاب'), findsOneWidget);
      expect(find.byIcon(Icons.person), findsOneWidget);

      // Skipped badge
      expect(find.text('متخطاة'), findsOneWidget);
      expect(find.byIcon(Icons.alt_route), findsOneWidget);
    });
  });
}
