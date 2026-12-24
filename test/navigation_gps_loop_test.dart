import 'package:beepgo_driver/connection/all_apis.dart';
import 'package:beepgo_driver/gui/languages/l10n/app_localizations.dart';
import 'package:beepgo_driver/gui/widgets/beepgo_internal_navigation_widget.dart';
import 'package:beepgo_driver/model/stop.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/model/trip_details.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/auth.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_navigation_flutter/google_navigation_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflineApis implements AllApis {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<Never>.error(Exception('offline'));
}

class _FakeAuth implements Auth {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _CountingViewModel extends ThisApplicationViewModel {
  _CountingViewModel()
      : super(apiService: _OfflineApis(), skipPlatformInit: true);

  int recorded = 0;

  @override
  void recordObservedPosition(Position pos) {
    recorded++;
    // stop a runaway loop here, otherwise the test itself would freeze
    if (recorded > 20) throw StateError('GPS position loop');
    super.recordObservedPosition(pos);
  }
}

Position _position(double lat, double lng) => Position(
      latitude: lat,
      longitude: lng,
      timestamp: DateTime(2026, 12, 22, 10),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

void main() {
  testWidgets('one GPS point is recorded once while the navigation is open',
      (tester) async {
    GoogleMapsNavigationAndroid.registerWith();
    SharedPreferences.setMockInitialValues({});
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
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
    if (serviceLocator.isRegistered<Auth>()) {
      serviceLocator.unregister<Auth>();
    }
    serviceLocator.registerSingleton<Auth>(_FakeAuth());

    final vm = _CountingViewModel();
    final trip = Trip(
      id: 200,
      plannedDate: '2026-12-22',
      startedAt: DateTime(2026, 12, 22, 9),
      plannedTripDetail: [
        TripDetails(
          id: 10,
          stopId: 1,
          tripId: 200,
          plannedTimeStamp: '10:00:00',
          stop: Stop(id: 1, name: 'محطة 1', lat: '30.0600', lng: '31.2500'),
        ),
      ],
    );

    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(360, 780),
        builder: (_, __) => MaterialApp(
          locale: const Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BeepGoInternalNavigationWidget(
            trip: trip,
            viewModel: vm,
            onExitNavigation: () {},
          ),
        ),
      ),
    );
    // map platform view is not available in tests; only the GPS handling matters here
    tester.takeException();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    vm.recordObservedPosition(_position(30.0444, 31.2357));
    await tester.pump(const Duration(milliseconds: 100));
    vm.recordObservedPosition(_position(30.0450, 31.2360));
    await tester.pump(const Duration(milliseconds: 100));

    expect(vm.recorded, 2);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
  });
}
