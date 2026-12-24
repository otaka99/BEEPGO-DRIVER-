import 'package:beepgo_driver/gui/languages/l10n/app_localizations.dart';
import 'package:beepgo_driver/utils/trip_start_permissions_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('executeStartTripFromRing permission gate', () {
    void mockGeolocator({
      required bool serviceEnabled,
      required LocationPermission checkPermission,
      LocationPermission? requestPermission,
    }) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/geolocator'),
        (call) async {
          switch (call.method) {
            case 'isLocationServiceEnabled':
              return serviceEnabled;
            case 'checkPermission':
              return checkPermission.index;
            case 'requestPermission':
              return (requestPermission ?? checkPermission).index;
          }
          return null;
        },
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/permissions/methods'),
        (call) async {
          if (call.method == 'checkPermissionStatus') {
            return 1; // PermissionStatus.granted
          }
          if (call.method == 'requestPermissions') {
            return <int, int>{17: 1};
          }
          return null;
        },
      );
    }

    testWidgets(
      'when GPS is disabled, shows message and opens trip screen without starting trip',
      (tester) async {
        mockGeolocator(
          serviceEnabled: false,
          checkPermission: LocationPermission.whileInUse,
        );

        bool startTripCalled = false;
        bool openTripCalled = false;
        bool? openedWithNav;

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ar'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    executeStartTripFromRing(
                      context: context,
                      alreadyStarted: false,
                      onStartTrip: () async {
                        startTripCalled = true;
                      },
                      onOpenTrip: ({required bool initialNavigationActive}) {
                        openTripCalled = true;
                        openedWithNav = initialNavigationActive;
                      },
                    );
                  },
                  child: const Text('start'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('start'));
        await tester.pumpAndSettle();

        expect(startTripCalled, isFalse);
        expect(openTripCalled, isTrue);
        expect(openedWithNav, isFalse);
        expect(
          find.text('يرجى تفعيل خدمة الموقع (GPS) أولاً لبدء الرحلة.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when location permission is denied, shows message and opens trip screen without starting trip',
      (tester) async {
        mockGeolocator(
          serviceEnabled: true,
          checkPermission: LocationPermission.denied,
          requestPermission: LocationPermission.denied,
        );

        bool startTripCalled = false;
        bool openTripCalled = false;
        bool? openedWithNav;

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ar'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    executeStartTripFromRing(
                      context: context,
                      alreadyStarted: false,
                      onStartTrip: () async {
                        startTripCalled = true;
                      },
                      onOpenTrip: ({required bool initialNavigationActive}) {
                        openTripCalled = true;
                        openedWithNav = initialNavigationActive;
                      },
                    );
                  },
                  child: const Text('start'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('start'));
        await tester.pumpAndSettle();

        expect(startTripCalled, isFalse);
        expect(openTripCalled, isTrue);
        expect(openedWithNav, isFalse);
        expect(
          find.text('إذن الموقع مطلوب لبدء الرحلة ومشاركة موقع الحافلة.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when GPS and location permission are granted, starts trip and opens navigation',
      (tester) async {
        mockGeolocator(
          serviceEnabled: true,
          checkPermission: LocationPermission.whileInUse,
        );

        bool startTripCalled = false;
        bool openTripCalled = false;
        bool? openedWithNav;

        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('ar'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    executeStartTripFromRing(
                      context: context,
                      alreadyStarted: false,
                      onStartTrip: () async {
                        startTripCalled = true;
                      },
                      onOpenTrip: ({required bool initialNavigationActive}) {
                        openTripCalled = true;
                        openedWithNav = initialNavigationActive;
                      },
                    );
                  },
                  child: const Text('start'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('start'));
        await tester.pumpAndSettle();

        expect(startTripCalled, isTrue);
        expect(openTripCalled, isTrue);
        expect(openedWithNav, isTrue);
      },
    );
  });
}
