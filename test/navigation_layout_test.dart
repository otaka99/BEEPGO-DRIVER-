import 'package:beepgo_driver/gui/widgets/driver_today_summary.dart';
import 'package:beepgo_driver/utils/network_check.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:beepgo_driver/gui/widgets/driver_navigation_bar.dart';
import 'package:beepgo_driver/gui/design/bg_buttons.dart';
import 'package:beepgo_driver/gui/languages/l10n/app_localizations.dart';

void main() {
  test('Only confirmed offline status overrides API errors', () {
    expect(NetworkCheck.isOffline(null), isFalse);
    expect(NetworkCheck.isOffline([ConnectivityResult.none]), isTrue);
    expect(NetworkCheck.isOffline([ConnectivityResult.ethernet]), isFalse);
    expect(
      NetworkCheck.isOffline([
        ConnectivityResult.none,
        ConnectivityResult.mobile,
      ]),
      isFalse,
    );
  });
  for (final lang in ['ar', 'en']) {
    for (final width in [320.0, 360.0, 412.0, 768.0]) {
      testWidgets('$lang navigation and buttons at $width', (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 700));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        for (final scale in [1.0, 1.5, 2.0]) {
          var selected = -1;
          final inset = scale == 1.5 ? 0.0 : 48.0;
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(lang),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 700),
                  padding: EdgeInsets.only(bottom: inset),
                  textScaler: TextScaler.linear(scale),
                ),
                child: Scaffold(
                  body: ListView(
                    children: [
                      const DriverTodaySummary(
                        todayTripsCount: 12,
                        todayCash: 1200,
                        totalRevenue: 123456.5,
                        ratingAverage: 4.5,
                      ),
                      BgPrimaryButton(
                        label: lang == 'ar'
                            ? 'العودة للأسبوع الحالي وعرض الرحلات'
                            : 'Return to this week and display trips',
                        icon: Icons.today,
                        onPressed: () {},
                      ),
                    ],
                  ),
                  bottomNavigationBar: DriverNavigationBar(
                    currentIndex: 1,
                    onSelected: (i) => selected = i,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final tabs = find.descendant(
            of: find.byType(DriverNavigationBar),
            matching: find.byType(InkWell),
          );
          expect(tabs, findsNWidgets(3));
          for (var i = 0; i < 3; i++) {
            expect(
              tester.getBottomLeft(tabs.at(i)).dy,
              lessThanOrEqualTo(700 - inset),
            );
            await tester.tap(tabs.at(i));
            expect(selected, i);
          }
        }
      });
    }
  }
}
