import 'dart:convert';
import 'dart:io';

import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/gui/languages/l10n/app_localizations.dart';
import 'package:beepgo_driver/gui/widgets/driver_diagnostics_status_bar.dart';
import 'package:beepgo_driver/gui/widgets/driver_route_timeline_widget.dart';
import 'package:beepgo_driver/gui/widgets/driver_today_trips_list.dart';
import 'package:beepgo_driver/gui/widgets/driver_trip_action_buttons.dart';
import 'package:beepgo_driver/gui/widgets/driver_trip_main_route_card.dart';
import 'package:beepgo_driver/gui/widgets/driver_upcoming_trip_card.dart';
import 'package:beepgo_driver/model/route_info.dart';
import 'package:beepgo_driver/model/stop.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/model/trip_details.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/auth.dart';
import 'package:beepgo_driver/utils/navigation_launcher_helper.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';

void _setPhoneViewport(WidgetTester tester, {double width = 412, double height = 915}) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _wrapRtlScreen(
  Widget child, {
  double width = 412,
  double textScale = 1.0,
}) {
  return ScreenUtilInit(
    designSize: const Size(390, 844),
    minTextAdapt: true,
    builder: (_, __) => MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      builder: textScale == 1.0
          ? null
          : (context, appChild) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(textScale),
                ),
                child: appChild!,
              ),
      home: Scaffold(
        body: SizedBox(
          width: width,
          child: child,
        ),
      ),
    ),
  );
}

Trip _buildSampleTrip({
  DateTime? startedAt,
  DateTime? movementStartedAt,
  DateTime? endedAt,
  bool? cancelled,
  String? firstLat = '30.0444',
  String? firstLng = '31.2357',
  String firstStopName =
      'محطة القاهرة الرئيسية موقف عبد المنعم رياض التحرير البوابة الشمالية',
  String secondStopName = 'محطة سيدي جابر بالإسكندرية البوابة الشرقية الرئيسية',
}) {
  return Trip(
    id: 777,
    plannedDate: '2026-11-12',
    startedAt: startedAt,
    movementStartedAt: movementStartedAt,
    endedAt: endedAt,
    cancelled: cancelled,
    rawPlateNumber: 'أ ب ج ١٢٣',
    driverFare: 250.0,
    reservedSeats: 5,
    route: RouteInfo(
      id: 1,
      name: 'القاهرة - الإسكندرية',
      stopsCount: 2,
    ),
    plannedTripDetail: [
      TripDetails(
        stopId: 10,
        plannedTimeStamp: '09:00:00',
        stop: Stop(
          id: 10,
          name: firstStopName,
          lat: firstLat,
          lng: firstLng,
        ),
      ),
      TripDetails(
        stopId: 20,
        plannedTimeStamp: '12:00:00',
        stop: Stop(
          id: 20,
          name: secondStopName,
          lat: '31.2156',
          lng: '29.9553',
        ),
      ),
    ],
  );
}

void main() {
  group('D-05: Stop name display clarity without 1-line truncation', () {
    testWidgets(
      'DriverTripMainRouteCard, DriverTodayTripsList, and DriverRouteTimelineWidget render long Arabic stop names up to 2 lines without overflow',
      (tester) async {
        _setPhoneViewport(tester);
        final trip = _buildSampleTrip();

        await tester.pumpWidget(
          _wrapRtlScreen(
            SingleChildScrollView(
              child: Column(
                children: [
                  DriverTripMainRouteCard(
                    trip: trip,
                    status: 'not_started',
                    statusLabel: 'مجدولة',
                    statusColor: Colors.blue,
                  ),
                  DriverRouteTimelineWidget(
                    trip: trip,
                    currentStopIndex: 0,
                    tripStatus: 'not_started',
                  ),
                  DriverTodayTripsList(
                    trips: [trip],
                    vm: _FakeVm(),
                  ),
                ],
              ),
            ),
            textScale: 0.65,
          ),
        );
        await tester.pumpAndSettle();

        final mainRouteTexts = tester.widgetList<Text>(
          find.descendant(
            of: find.byType(DriverTripMainRouteCard),
            matching: find.byType(Text),
          ),
        );
        final startNameText = mainRouteTexts.firstWhere(
          (t) => (t.data ?? '').contains('موقف عبد المنعم رياض'),
        );
        expect(startNameText.maxLines, 2);
        expect(startNameText.softWrap, true);

        final timelineTexts = tester.widgetList<Text>(
          find.descendant(
            of: find.byType(DriverRouteTimelineWidget),
            matching: find.byType(Text),
          ),
        );
        final timelineStopText = timelineTexts.firstWhere(
          (t) => (t.data ?? '').contains('موقف عبد المنعم رياض'),
        );
        expect(timelineStopText.maxLines, 2);
        expect(timelineStopText.softWrap, true);
      },
    );
  });

  group('D-36: Pre-trip navigation to starting stop', () {
    test('resolves authoritative first stop and blocks invalid/started/cancelled trips', () async {
      final validTrip = _buildSampleTrip();
      expect(NavigationLauncherHelper.canLaunchPreTripToFirstStop(validTrip), true);
      final resolved = NavigationLauncherHelper.resolvePreTripFirstStop(validTrip);
      expect(resolved, isNotNull);
      expect(resolved!.lat, closeTo(30.0444, 0.0001));
      expect(resolved.lng, closeTo(31.2357, 0.0001));

      double? launchedLat;
      double? launchedLng;
      final ok = await NavigationLauncherHelper.launchPreTripToFirstStop(
        validTrip,
        launcher: (lat, lng, _) async {
          launchedLat = lat;
          launchedLng = lng;
          return true;
        },
      );
      expect(ok, true);
      expect(launchedLat, closeTo(30.0444, 0.0001));
      expect(launchedLng, closeTo(31.2357, 0.0001));

      // Missing coordinates on first stop must NOT fall back to second stop
      final missingCoordsTrip = _buildSampleTrip(firstLat: null, firstLng: null);
      expect(NavigationLauncherHelper.resolvePreTripFirstStop(missingCoordsTrip), isNull);
      expect(NavigationLauncherHelper.canLaunchPreTripToFirstStop(missingCoordsTrip), false);

      // Zero coordinates rejected
      final zeroCoordsTrip = _buildSampleTrip(firstLat: '0', firstLng: '0');
      expect(NavigationLauncherHelper.canLaunchPreTripToFirstStop(zeroCoordsTrip), false);

      // Already started trip hides pre-trip first-stop action
      final startedTrip = _buildSampleTrip(movementStartedAt: DateTime.now());
      expect(NavigationLauncherHelper.canLaunchPreTripToFirstStop(startedTrip), false);

      // Cancelled/ended trips also rejected
      expect(
        NavigationLauncherHelper.canLaunchPreTripToFirstStop(_buildSampleTrip(cancelled: true)),
        false,
      );
      expect(
        NavigationLauncherHelper.canLaunchPreTripToFirstStop(_buildSampleTrip(endedAt: DateTime.now())),
        false,
      );
    });

    testWidgets('DriverTripActionButtons shows pre-trip CTA when coordinates exist and hides when missing or started', (tester) async {
      _setPhoneViewport(tester);
      bool tapped = false;
      final validTrip = _buildSampleTrip();

      await tester.pumpWidget(
        _wrapRtlScreen(
          DriverTripActionButtons(
            trip: validTrip,
            tripStatus: 'not_started',
            onStartTrip: () {},
            onEnterNavigation: () {},
            onViewMap: () {},
            onLateStartRequested: () {},
            onNavigateToFirstStop: () {
              tapped = true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final btnFinder = find.text('روح لنقطة البداية');
      expect(btnFinder, findsOneWidget);
      await tester.tap(btnFinder);
      await tester.pump();
      expect(tapped, true);

      // Missing coordinates -> hidden
      final missingTrip = _buildSampleTrip(firstLat: null, firstLng: null);
      await tester.pumpWidget(
        _wrapRtlScreen(
          DriverTripActionButtons(
            trip: missingTrip,
            tripStatus: 'not_started',
            onStartTrip: () {},
            onEnterNavigation: () {},
            onViewMap: () {},
            onLateStartRequested: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('روح لنقطة البداية'), findsNothing);

      // DriverUpcomingTripCard pre-trip CTA visibility
      await tester.pumpWidget(
        _wrapRtlScreen(
          SingleChildScrollView(
            child: DriverUpcomingTripCard(trip: validTrip, vm: _FakeVm()),
          ),
          textScale: 0.5,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('روح لنقطة البداية'), findsOneWidget);

      await tester.pumpWidget(
        _wrapRtlScreen(
          SingleChildScrollView(
            child: DriverUpcomingTripCard(trip: missingTrip, vm: _FakeVm()),
          ),
          textScale: 0.5,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('روح لنقطة البداية'), findsNothing);
    });
  });

  group('D-37: Status bar visibility, diagnostics bar, and real app version', () {
    test('formatAppVersionInfo formats real version and build number without hardcoded string', () {
      final info = PackageInfo(
        appName: 'BeepGo Driver',
        packageName: 'com.beepgo.driver',
        version: '3.2.0',
        buildNumber: '48',
      );
      expect(ThisApplicationViewModel.formatAppVersionInfo(info), '3.2.0 (48)');

      final mainSrc = File('lib/main.dart').readAsStringSync();
      expect(mainSrc.contains('SystemUiOverlay.top'), true);
      expect(mainSrc.contains('SystemUiOverlay.bottom'), true);

      final moreSrc = File('lib/gui/screens/more_screen.dart').readAsStringSync();
      expect(moreSrc.contains('2.4.1'), false);
    });

    testWidgets('DriverDiagnosticsStatusBar displays connectivity and honest last-sync timestamp', (tester) async {
      _setPhoneViewport(tester);
      await tester.pumpWidget(
        _wrapRtlScreen(
          const DriverDiagnosticsStatusBar(
            isConnected: true,
            lastSyncAt: null,
            versionLabel: '1.0.0 (2)',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('متصل'), findsOneWidget);
      expect(find.text('آخر مزامنة: --'), findsOneWidget);
      expect(find.text('v1.0.0 (2)'), findsOneWidget);

      await tester.pumpWidget(
        _wrapRtlScreen(
          DriverDiagnosticsStatusBar(
            isConnected: false,
            lastSyncAt: DateTime(2026, 11, 12, 14, 5),
            versionLabel: '1.0.0 (2)',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('غير متصل'), findsOneWidget);
      expect(find.text('آخر مزامنة: 14:05'), findsOneWidget);
    });

    test('ThisApplicationViewModel updates lastSuccessfulTripSyncAt only on genuine fetch success', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      bool shouldFail = true;

      if (serviceLocator.isRegistered<AllApis>()) {
        serviceLocator.unregister<AllApis>();
      }
      if (serviceLocator.isRegistered<Auth>()) {
        serviceLocator.unregister<Auth>();
      }
      serviceLocator.registerSingleton<Auth>(_FakeAuth());
      serviceLocator.registerSingleton<AllApis>(
        AllApis(
          httpClient: MockClient((request) async {
            if (shouldFail) {
              return http.Response(jsonEncode({'message': 'Server Error'}), 500);
            }
            return http.Response(
              jsonEncode({
                'success': true,
                'trip': {
                  'id': 777,
                  'route_id': 1,
                  'planned_date': '2026-11-12',
                  'planned_trip_details': [],
                },
                'passengers_by_stop': [],
              }),
              200,
              headers: {'content-type': 'application/json'},
            );
          }),
        ),
      );

      final vm = ThisApplicationViewModel();
      vm.apiToken = 'test-token';
      expect(vm.lastSuccessfulTripSyncAt, isNull);
      expect(vm.latestSuccessfulSyncAt, isNull);

      // Failed sync must NOT update lastSuccessfulTripSyncAt
      await vm.fetchPlannedTripDetailsQuietly(777, forceFresh: true);
      expect(vm.lastSuccessfulTripSyncAt, isNull);

      // Genuine successful sync MUST update lastSuccessfulTripSyncAt
      shouldFail = false;
      final fetched = await vm.fetchPlannedTripDetailsQuietly(777, forceFresh: true);
      expect(fetched, isNotNull);
      expect(vm.lastSuccessfulTripSyncAt, isNotNull);
      expect(vm.latestSuccessfulSyncAt, isNotNull);

      await Future<void>.delayed(const Duration(milliseconds: 50));
      vm.dispose();
      if (serviceLocator.isRegistered<AllApis>()) {
        serviceLocator.unregister<AllApis>();
      }
      if (serviceLocator.isRegistered<Auth>()) {
        serviceLocator.unregister<Auth>();
      }
    });
  });
}

class _FakeAuth implements Auth {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeVm extends ChangeNotifier implements ThisApplicationViewModel {
  @override
  String getTripStatus(int tripId, String? plannedDate, String? startTime) =>
      'not_started';

  @override
  bool get isGpsBlocked => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
