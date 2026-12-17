import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../model/trip_history_item.dart';
import '../../utils/app_theme.dart';

/// Separate from the live trip list so past dates cannot trigger trip actions.
class CompletedScheduleDay extends StatefulWidget {
  const CompletedScheduleDay({
    super.key,
    required this.day,
    required this.driverId,
    required this.load,
  });
  final DateTime day;
  final Object? driverId;
  final Future<TripHistoryResponse> Function() load;
  @override
  State<CompletedScheduleDay> createState() => CompletedScheduleDayState();
}

class CompletedScheduleDayState extends State<CompletedScheduleDay> {
  late Future<TripHistoryResponse> history = widget.load();

  @override
  void didUpdateWidget(CompletedScheduleDay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.driverId != widget.driverId) history = widget.load();
  }

  Future<void> refresh() async {
    final request = widget.load();
    setState(() {
      history = request;
    });
    // FutureBuilder renders the error and retry action.
    await request.then<void>((_) {}, onError: (Object _) {});
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final ar = locale == 'ar';
    final date = DateFormat('EEEE d MMMM yyyy', locale).format(widget.day);
    final key = DateFormat('yyyy-MM-dd', 'en').format(widget.day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          date,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppTheme.primary,
          ),
        ),
        const SizedBox(height: 12),
        FutureBuilder<TripHistoryResponse>(
          future: history,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError || !snap.hasData) {
              return Column(
                children: [
                  Text(
                    ar
                        ? 'تعذّر تحميل سجل الرحلات'
                        : 'Could not load trip history',
                  ),
                  TextButton(
                    onPressed: refresh,
                    child: Text(ar ? 'إعادة المحاولة' : 'Retry'),
                  ),
                ],
              );
            }
            final items =
                snap.requireData.history
                    .where(
                      (t) =>
                          t.cancelledAt == null &&
                          (t.endedAt?.isNotEmpty ?? false) &&
                          (t.plannedDate?.startsWith(key) ?? false),
                    )
                    .toList()
                  ..sort(
                    (a, b) => (a.scheduledStartTime ?? a.startedAt ?? '')
                        .compareTo(b.scheduledStartTime ?? b.startedAt ?? ''),
                  );
            if (items.isEmpty) {
              return Text(
                ar
                    ? 'لا توجد رحلات مكتملة لهذا اليوم'
                    : 'No completed trips on this day',
              );
            }
            return Column(
              children: [for (final t in items) _card(t, locale, ar)],
            );
          },
        ),
      ],
    );
  }

  Widget _card(TripHistoryItem trip, String locale, bool ar) {
    final start = DateTime.tryParse(
      trip.startedAt ?? trip.scheduledStartTime ?? '',
    );
    final end = DateTime.tryParse(trip.endedAt ?? '');
    final time = DateFormat.jm(locale);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.lightGrey),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle_rounded, color: Color(0xFF15803D)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  trip.route?.name ?? (ar ? 'رحلة مكتملة' : 'Completed trip'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primary,
                  ),
                ),
                Text(
                  [
                    ar ? 'مكتملة' : 'Completed',
                    if (start != null) time.format(start),
                    if (end != null)
                      (ar ? 'حتى ' : 'until ') + time.format(end),
                  ].join('  '),
                  style: const TextStyle(color: AppTheme.normalGrey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
