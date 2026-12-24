import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/gui/languages/l10n/app_localizations.dart';
import 'package:beepgo_driver/gui/widgets/beepgo_internal_navigation_widget.dart';
import 'package:beepgo_driver/model/stop.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/model/trip_details.dart';
import 'package:beepgo_driver/model/trip_lifecycle.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/auth.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAuth implements Auth {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _EndTripApis extends AllApis {
  Object? errorToThrow;
  int startEndTripCalls = 0;

  @override
  Future<dynamic> startEndTrip(String token, int? tripId, int startOrEnd) async {
    startEndTripCalls++;
    if (errorToThrow != null) {
      throw errorToThrow!;
    }
    return {'success': true};
  }

  @override
  Future<Trip> getPlannedTripDetails(String token, int? id) =>
      Future<Never>.error(Exception('offline'));
}

Trip _finalStopTrip() => Trip(
      id: 300,
      plannedDate: '2026-12-24',
      startedAt: DateTime(2026, 12, 24, 9),
      lifecycle: TripLifecycle(
        tripPhase: 'arrived_at_final_stop',
      ),
      plannedTripDetail: [
        TripDetails(
          id: 10,
          stopId: 1,
          tripId: 300,
          plannedTimeStamp: '10:00:00',
          actualTimestamp: '10:00:00',
          stop: Stop(id: 1, name: 'المحطة النهائية', lat: '30.0600', lng: '31.2500'),
        ),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BeepGoInternalNavigationWidget end-trip button', () {
    late List<String> toastMessages;

    setUp(() {
      GoogleMapsNavigationAndroid.registerWith();
      toastMessages = [];
      SharedPreferences.setMockInitialValues({});

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/geolocator'),
        (call) async {
          switch (call.method) {
            case 'isLocationServiceEnabled':
              return true;
            case 'checkPermission':
              return LocationPermission.whileInUse.index;
          }
          return null;
        },
      );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('PonnamKarthik/fluttertoast'),
        (call) async {
          if (call.method == 'showToast' && call.arguments is Map) {
            final msg = (call.arguments as Map)['msg']?.toString();
            if (msg != null) toastMessages.add(msg);
          }
          return true;
        },
      );

      if (serviceLocator.isRegistered<Auth>()) {
        serviceLocator.unregister<Auth>();
      }
      serviceLocator.registerSingleton<Auth>(_FakeAuth());
    });

    testWidgets(
      'when end-trip fails, driver stays on trip screen and sees the error',
      (tester) async {
        final apis = _EndTripApis()
          ..errorToThrow = ApiException('الرحلة بها ركاب لم ينزلوا بعد', statusCode: 422);
        final vm = ThisApplicationViewModel(
          apiService: apis,
          skipPlatformInit: true,
        )..apiToken = 'test-token';

        bool exitCalled = false;
        final trip = _finalStopTrip();

        await tester.pumpWidget(
          ChangeNotifierProvider<ThisApplicationViewModel>.value(
            value: vm,
            child: ScreenUtilInit(
              designSize: const Size(360, 780),
              builder: (_, __) => MaterialApp(
                locale: const Locale('ar'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: BeepGoInternalNavigationWidget(
                  trip: trip,
                  viewModel: vm,
                  onExitNavigation: () {
                    exitCalled = true;
                  },
                ),
              ),
            ),
          ),
        );
        tester.takeException();
        await tester.pump(const Duration(milliseconds: 100));

        final endBtn = find.text('إنهاء الرحلة');
        expect(endBtn, findsOneWidget);

        await tester.tap(endBtn);
        await tester.pump(const Duration(milliseconds: 100));

        expect(apis.startEndTripCalls, 1);
        expect(exitCalled, isFalse);
        expect(find.byType(BeepGoInternalNavigationWidget), findsOneWidget);
        expect(vm.lastEndTripError, 'الرحلة بها ركاب لم ينزلوا بعد');
        expect(toastMessages, contains('الرحلة بها ركاب لم ينزلوا بعد'));

        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'when end-trip succeeds, onExitNavigation closes the trip screen',
      (tester) async {
        final apis = _EndTripApis();
        final vm = ThisApplicationViewModel(
          apiService: apis,
          skipPlatformInit: true,
        )..apiToken = 'test-token';

        bool exitCalled = false;
        final trip = _finalStopTrip();

        await tester.pumpWidget(
          ChangeNotifierProvider<ThisApplicationViewModel>.value(
            value: vm,
            child: ScreenUtilInit(
              designSize: const Size(360, 780),
              builder: (_, __) => MaterialApp(
                locale: const Locale('ar'),
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: BeepGoInternalNavigationWidget(
                  trip: trip,
                  viewModel: vm,
                  onExitNavigation: () {
                    exitCalled = true;
                  },
                ),
              ),
            ),
          ),
        );
        tester.takeException();
        await tester.pump(const Duration(milliseconds: 100));

        final endBtn = find.text('إنهاء الرحلة');
        expect(endBtn, findsOneWidget);

        await tester.tap(endBtn);
        await tester.pump(const Duration(milliseconds: 100));

        expect(apis.startEndTripCalls, 1);
        expect(exitCalled, isTrue);
        expect(vm.lastEndTripError, isNull);
        expect(toastMessages, isEmpty);

        await tester.pumpWidget(const SizedBox());
      },
    );
  });
}
