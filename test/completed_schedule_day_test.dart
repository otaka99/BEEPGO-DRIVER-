import 'package:intl/date_symbol_data_local.dart';
import 'package:beepgo_driver/gui/widgets/completed_schedule_day.dart';
import 'package:beepgo_driver/model/trip_history_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(() => initializeDateFormatting());
  testWidgets(
    'Only completed trips on selected date, read-only and scoped to driver',
    (tester) async {
      var loads = 0;
      Widget day(int date, int driver) => MaterialApp(
        home: Scaffold(
          body: CompletedScheduleDay(
            day: DateTime(2026, 12, date),
            driverId: driver,
            load: () async {
              loads++;
              return TripHistoryResponse(
                history: [
                  for (final name in [
                    'Completed route',
                    'Cancelled route',
                    'Running route',
                    'Other date',
                  ])
                    TripHistoryItem.fromJson({
                      'route': {'name': name},
                      'planned_date': name == 'Other date'
                          ? '2026-12-14'
                          : '2026-12-15',
                      'started_at': '2026-12-15 09:00:00',
                      if (name != 'Running route')
                        'ended_at': '2026-12-15 10:00:00',
                      if (name == 'Cancelled route')
                        'cancelled_at': '2026-12-15 09:30:00',
                    }),
                ],
              );
            },
          ),
        ),
      );
      await tester.pumpWidget(day(15, 1));
      await tester.pumpAndSettle();
      expect(find.text('Completed route'), findsOneWidget);
      expect(find.text('Running route'), findsNothing);
      expect(find.text('Cancelled route'), findsNothing);
      expect(find.text('Other date'), findsNothing);
      expect(find.byType(ElevatedButton), findsNothing);
      await tester.pumpWidget(day(14, 1));
      expect(find.text('Other date'), findsOneWidget);
      expect(loads, 1);
      await tester.pumpWidget(day(13, 2));
      await tester.pumpAndSettle();
      expect(loads, 2);
      expect(find.text('No completed trips on this day'), findsOneWidget);
    },
  );
  testWidgets(
    'History failure can be retried without reporting a false empty day',
    (tester) async {
      var attempts = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CompletedScheduleDay(
              day: DateTime(2026),
              driverId: 1,
              load: () async {
                if (++attempts == 1) throw Exception('Offline');
                return TripHistoryResponse(history: []);
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could not load trip history'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No completed trips on this day'), findsOneWidget);
    },
  );
}
