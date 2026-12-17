import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';

import '../../model/trip.dart';
import '../widgets/completed_schedule_day.dart';
import '../../services/trip_readiness_alarm_service.dart';
import '../../utils/tools.dart';
import '../design/bg_design.dart';
import '../../view_models/this_application_view_model.dart';
import '../languages/l10n/app_localizations.dart';
import 'current_trip_screen.dart';

class WeeklyScheduleScreen extends StatefulWidget {
  const WeeklyScheduleScreen({super.key});

  @override
  State<WeeklyScheduleScreen> createState() => _WeeklyScheduleScreenState();
}

class _WeeklyScheduleScreenState extends State<WeeklyScheduleScreen> {
  int _weekOffset = 0;
  final _historyKey = GlobalKey<CompletedScheduleDayState>();
  DateTime? _selectedDay;
  final ScrollController _dayScrollController = ScrollController();
  final Set<int> _expandedTripIds = {};
  final List<GlobalKey> _dayKeys = List.generate(7, (_) => GlobalKey());
  bool _pendingScrollToSelected = true;

  void _scheduleScrollToSelected(int selectedIndex) {
    if (selectedIndex < 0 || selectedIndex >= _dayKeys.length) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _dayKeys[selectedIndex].currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          alignment: 0.5,
        );
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
      if (vm.myTrips.isEmpty) {
        vm.getDriverTripsEndpoint();
      } else {
        TripReadinessAlarmService().syncAlarmsForTrips(vm.myTrips);
      }
    });
  }

  @override
  void dispose() {
    _dayScrollController.dispose();
    super.dispose();
  }

  DateTime _getStartOfWeek(DateTime now) {
    // Sunday as start of 7-day week
    final daysToSubtract = now.weekday % 7;
    final start = DateTime(now.year, now.month, now.day).subtract(Duration(days: daysToSubtract));
    return DateTime(start.year, start.month, start.day + (_weekOffset * 7));
  }

  List<DateTime> _getSevenDays(DateTime startOfWeek) {
    return List.generate(
      7,
      (i) => DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day + i),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'moving_to_stop':
      case 'at_stop':
      case 'running':
        return const Color(0xFF16A34A);
      case 'completed':
        return const Color(0xFF64748B);
      case 'cancelled':
      case 'deleted':
        return const Color(0xFFEF4444);
      case 'ready_to_move':
      case 'scheduled':
      default:
        return BgColors.orange;
    }
  }

  String _getStatusText(AppLocalizations? loc, String status) {
    switch (status) {
      case 'moving_to_stop':
      case 'at_stop':
      case 'running':
        return loc?.running ?? "جارية";
      case 'completed':
        return loc?.completed ?? "مكتملة";
      case 'cancelled':
      case 'deleted':
        return loc?.cancelled ?? "ملغاة";
      case 'ready_to_move':
      case 'scheduled':
      default:
        return loc?.upcoming ?? "قادمة";
    }
  }

  String? _getEstimatedDuration(Trip trip) {
    final firstStop = (trip.plannedTripDetail != null && trip.plannedTripDetail!.isNotEmpty)
        ? trip.plannedTripDetail!.first
        : null;
    final lastStop = (trip.plannedTripDetail != null && trip.plannedTripDetail!.isNotEmpty)
        ? trip.plannedTripDetail!.last
        : null;

    if (firstStop?.plannedTimeStamp == null || lastStop?.plannedTimeStamp == null) {
      return null;
    }

    final startDt = Tools.safeParseTripDateTime(trip.plannedDate, firstStop!.plannedTimeStamp);
    final endDt = Tools.safeParseTripDateTime(trip.plannedDate, lastStop!.plannedTimeStamp);

    if (startDt != null && endDt != null && endDt.isAfter(startDt)) {
      final diffMinutes = endDt.difference(startDt).inMinutes;
      if (diffMinutes > 0) {
        if (diffMinutes >= 60) {
          final hours = diffMinutes ~/ 60;
          final mins = diffMinutes % 60;
          if (mins == 0) {
            return "$hours س";
          }
          return "$hours س $mins د";
        }
        return "$diffMinutes دقيقة";
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final localeStr = Localizations.localeOf(context).languageCode;
    final isArabic = localeStr == 'ar';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startOfWeek = _getStartOfWeek(now);
    final endOfWeek = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day + 6);
    final days = _getSevenDays(startOfWeek);

    // Active selected day: selectedDay if inside this week, else today (if in this week), else days.first
    DateTime activeSelectedDay;
    if (_selectedDay != null && days.any((d) => Tools.isSameLocalDate(d, _selectedDay))) {
      activeSelectedDay = _selectedDay!;
    } else if (days.any((d) => Tools.isSameLocalDate(d, today))) {
      activeSelectedDay = today;
    } else {
      activeSelectedDay = days.first;
    }

    final startDateFormatted = DateFormat(
      startOfWeek.year == endOfWeek.year ? 'd MMMM' : 'd MMMM yyyy',
      localeStr,
    ).format(startOfWeek);
    final endDateFormatted = DateFormat('d MMMM yyyy', localeStr).format(endOfWeek);
    final rangeStr = "$startDateFormatted - $endDateFormatted";

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        title: Text(
          loc?.weeklySchedule ?? "الجدول الأسبوعي",
          style: TextStyle(
            color: const Color(0xFF082C69),
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
      ),
      body: Consumer<ThisApplicationViewModel>(
        builder: (context, vm, child) {
          final isLoading = vm.tripsLoadingState.inLoading();
          final hasError = vm.tripsLoadingState.loadError != null;
          final trips = vm.myTrips;

          final past = activeSelectedDay.isBefore(today);
          if (!past && isLoading && trips.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF082C69)),
            );
          }

          if (!past && hasError && trips.isEmpty) {
            return Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.w),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.wifi_off_outlined, size: 48, color: Colors.grey),
                    SizedBox(height: 12.h),
                    Text(
                      loc?.failedToLoadWeeklySchedule ?? "تعذر تحميل الجدول الأسبوعي",
                      style: TextStyle(
                        fontSize: 15.sp,
                        color: const Color(0xFF082C69),
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: 16.h),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF082C69),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                        padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 10.h),
                      ),
                      onPressed: () => vm.getDriverTripsEndpoint(),
                      child: Text(
                        loc?.retry ?? "إعادة المحاولة",
                        style: const TextStyle(color: Colors.white, fontFamily: 'Cairo'),
                      ),
                    )
                  ],
                ),
              ),
            );
          }

          // Filter trips for the selected day
          final dayTrips = trips.where((t) {
            final tripDate = Tools.getTripLocalDate(t);
            return Tools.isSameLocalDate(tripDate, activeSelectedDay);
          }).toList();

          // Sort day trips by start time (earliest first)
          dayTrips.sort((a, b) {
            final dtA = Tools.getTripLocalDateTime(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
            final dtB = Tools.getTripLocalDateTime(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
            return dtA.compareTo(dtB);
          });

          if (_pendingScrollToSelected) {
            _pendingScrollToSelected = false;
            final selectedIndex = days.indexWhere(
              (d) => Tools.isSameLocalDate(d, activeSelectedDay),
            );
            _scheduleScrollToSelected(selectedIndex);
          }

          return RefreshIndicator(
            color: const Color(0xFF082C69),
            onRefresh: () async {
              if (past) {
                await _historyKey.currentState?.refresh();
              } else {
                await vm.getDriverTripsEndpoint();
              }
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: 8.h),

                  // 1. Week Navigation Bar
                  _buildWeekNavigationBar(isArabic, rangeStr),

                  SizedBox(height: 12.h),

                  // 2. Horizontal 7-Day Selector Bar
                  _buildDaysSelector(days, activeSelectedDay, now, localeStr, isArabic),

                  SizedBox(height: 14.h),

                  if (past)
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.w),
                      child: CompletedScheduleDay(
                        key: _historyKey,
                        driverId: vm.currentUser?.id,
                        day: activeSelectedDay,
                        load: () => vm.getTripHistoryEndpoint('completed'),
                      ),
                    )
                  else ...[
                    // 3. Selected Day Title & Count
                    _buildSelectedDayHeader(activeSelectedDay, now, dayTrips.length, localeStr, isArabic),

                    SizedBox(height: 10.h),

                    // 4. Trips List or Empty State
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.w),
                      child: dayTrips.isEmpty
                          ? _buildEmptyState(context, isArabic)
                          : Column(
                              children: dayTrips
                                  .map((trip) => _buildTripCard(context, vm, trip, loc, isArabic))
                                  .toList(),
                            ),
                    ),

                  ],
                  SizedBox(height: 24.h),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// 1. Week Navigation Bar
  Widget _buildWeekNavigationBar(bool isArabic, String rangeStr) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 3),
          )
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Previous week button
          IconButton(
            visualDensity: VisualDensity.compact,
            splashRadius: 20.r,
            icon: Icon(
              isArabic ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
              textDirection: TextDirection.ltr,
              color: const Color(0xFF082C69),
              size: 26.w,
            ),
            tooltip: isArabic ? "الأسبوع السابق" : "Previous Week",
            onPressed: () {
              setState(() {
                _weekOffset--;
                _selectedDay = null;
                _pendingScrollToSelected = true;
              });
            },
          ),

          // Week Range Display + Return to Current Week if offset != 0
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    rangeStr,
                    style: TextStyle(
                      color: const Color(0xFF082C69),
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
                if (_weekOffset != 0) ...[
                  SizedBox(height: 2.h),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _weekOffset = 0;
                        _selectedDay = null;
                        _pendingScrollToSelected = true;
                      });
                    },
                    child: Text(
                      isArabic ? "العودة للأسبوع الحالي" : "Back to current week",
                      style: TextStyle(
                        color: BgColors.orange,
                        fontSize: 11.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Next week button
          IconButton(
            visualDensity: VisualDensity.compact,
            splashRadius: 20.r,
            icon: Icon(
              isArabic ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
              textDirection: TextDirection.ltr,
              color: const Color(0xFF082C69),
              size: 26.w,
            ),
            tooltip: isArabic ? "الأسبوع التالي" : "Next Week",
            onPressed: () {
              setState(() {
                _weekOffset++;
                _selectedDay = null;
                _pendingScrollToSelected = true;
              });
            },
          ),
        ],
      ),
    );
  }

  /// 2. Horizontal 7-Day Selector Bar
  Widget _buildDaysSelector(
    List<DateTime> days,
    DateTime selectedDay,
    DateTime now,
    String localeStr,
    bool isArabic,
  ) {
    return SingleChildScrollView(
      controller: _dayScrollController,
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: 14.w),
      child: Row(
        children: List.generate(days.length, (index) {
          final day = days[index];
          final isSelected = Tools.isSameLocalDate(day, selectedDay);
          final isToday = Tools.isSameLocalDate(day, now);

          final dayName = DateFormat('E', localeStr).format(day);
          final dayNum = DateFormat('d', localeStr).format(day);
          final monthName = DateFormat('MMM', localeStr).format(day);

          return Padding(
            key: _dayKeys[index],
            padding: EdgeInsets.symmetric(horizontal: 4.w),
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedDay = day;
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                constraints: BoxConstraints(minWidth: 60.w),
                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF082C69) : Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF082C69)
                        : (isToday ? BgColors.orange.withValues(alpha: 0.6) : const Color(0xFFE2E8F0)),
                    width: isSelected || isToday ? 1.5 : 1.0,
                  ),
                  boxShadow: [
                    if (isSelected)
                      BoxShadow(
                        color: const Color(0xFF082C69).withValues(alpha: 0.28),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    else
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.02),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Day name (e.g. الأربعاء / Wed)
                    Text(
                      dayName,
                      style: TextStyle(
                        color: isSelected ? Colors.white.withValues(alpha: 0.9) : const Color(0xFF64748B),
                        fontSize: 11.sp,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: 4.h),

                    // Day number (e.g. 2)
                    Text(
                      dayNum,
                      style: TextStyle(
                        color: isSelected ? Colors.white : const Color(0xFF082C69),
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: 2.h),

                    // Month name (e.g. سبتمبر / Sep)
                    Text(
                      monthName,
                      style: TextStyle(
                        color: isSelected ? Colors.white.withValues(alpha: 0.75) : const Color(0xFF94A3B8),
                        fontSize: 10.sp,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: 6.h),

                    // Gold dot below selected day
                    Container(
                      width: 5.w,
                      height: 5.w,
                      decoration: BoxDecoration(
                        color: isSelected ? BgColors.orange : Colors.transparent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  /// 3. Selected Day Title & Count
  Widget _buildSelectedDayHeader(
    DateTime activeSelectedDay,
    DateTime now,
    int tripsCount,
    String localeStr,
    bool isArabic,
  ) {
    final isToday = Tools.isSameLocalDate(activeSelectedDay, now);
    final formattedDate = DateFormat('EEEE d MMMM', localeStr).format(activeSelectedDay);

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: BgColors.orange.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: const Icon(
              Icons.calendar_today_rounded,
              size: 18,
              color: BgColors.orange,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        formattedDate,
                        style: TextStyle(
                          color: const Color(0xFF082C69),
                          fontSize: 15.sp,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isToday) ...[
                      SizedBox(width: 8.w),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: BgColors.orange.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Text(
                          isArabic ? "اليوم" : "Today",
                          style: TextStyle(
                            color: const Color(0xFFD97706),
                            fontSize: 11.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: 2.h),
                Text(
                  tripsCount == 0
                      ? (isArabic ? "لا توجد رحلات مجدولة" : "No trips scheduled")
                      : (isArabic
                          ? "$tripsCount ${tripsCount == 1 ? 'رحلة مجدولة' : (tripsCount == 2 ? 'رحلتان مجدولتان' : 'رحلات مجدولة')}"
                          : "$tripsCount scheduled ${tripsCount == 1 ? 'trip' : 'trips'}"),
                  style: TextStyle(
                    color: const Color(0xFF64748B),
                    fontSize: 12.sp,
                    fontFamily: 'Cairo',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 4. Trip Card (D-15: At-a-glance shows line, time, first stop, passenger count only; everything else on tap)
  Widget _buildTripCard(
    BuildContext context,
    ThisApplicationViewModel vm,
    Trip trip,
    AppLocalizations? loc,
    bool isArabic,
  ) {
    final firstStop = (trip.plannedTripDetail != null && trip.plannedTripDetail!.isNotEmpty)
        ? trip.plannedTripDetail!.first
        : null;
    final lastStop = (trip.plannedTripDetail != null && trip.plannedTripDetail!.isNotEmpty)
        ? trip.plannedTripDetail!.last
        : null;

    final notAvailableStr = loc?.notAvailable ?? (isArabic ? "غير متوفر" : "N/A");
    final startPoint = firstStop?.stop?.name ?? notAvailableStr;
    final endPoint = lastStop?.stop?.name ?? notAvailableStr;
    final startTime = Tools.formatTripTime(trip.plannedDate, firstStop?.plannedTimeStamp);
    final durationStr = _getEstimatedDuration(trip);

    final rawStatus = vm.getTripStatus(
      trip.id ?? 0,
      trip.plannedDate,
      firstStop?.plannedTimeStamp,
    );
    final statusColor = _getStatusColor(rawStatus);
    final statusLabel = _getStatusText(loc, rawStatus);

    final routeName = trip.route?.name ?? (trip.id != null ? (isArabic ? "رحلة #${trip.id}" : "Trip #${trip.id}") : (loc?.routeNameNotSpecified ?? "مسار غير محدد"));
    final plate = trip.plateNumber.isNotEmpty && trip.plateNumber != "--" ? trip.plateNumber : notAvailableStr;

    final tripId = trip.id ?? 0;
    final isExpanded = _expandedTripIds.contains(tripId);
    final passengerCount = trip.reservedSeats ?? 0;
    final passengerLabel = isArabic
        ? "$passengerCount ${passengerCount == 1 ? 'راكب' : (passengerCount == 2 ? 'راكبان' : (passengerCount <= 10 ? 'ركاب' : 'راكباً'))}"
        : "$passengerCount ${passengerCount == 1 ? 'passenger' : 'passengers'}";

    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: isExpanded ? BgColors.orange : const Color(0xFFE2E8F0),
          width: isExpanded ? 1.5 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF082C69).withValues(alpha: isExpanded ? 0.08 : 0.04),
            blurRadius: isExpanded ? 14 : 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18.r),
        child: InkWell(
          borderRadius: BorderRadius.circular(18.r),
          onTap: () {
            setState(() {
              if (isExpanded) {
                _expandedTripIds.remove(tripId);
              } else {
                _expandedTripIds.add(tripId);
              }
            });
          },
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Line (Route Name) & Passenger Count Badge (at-a-glance header)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(6.w),
                            decoration: BoxDecoration(
                              color: const Color(0xFF082C69).withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(8.r),
                            ),
                            child: const Icon(
                              Icons.directions_bus_rounded,
                              size: 16,
                              color: Color(0xFF082C69),
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              routeName,
                              key: const Key('weekly_card_line'),
                              style: TextStyle(
                                color: const Color(0xFF082C69),
                                fontSize: 15.sp,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 8.w),
                    // Passenger Count Badge (D-10 privacy: count only, no identities)
                    Container(
                      key: const Key('weekly_card_passengers'),
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFF082C69).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.people_alt_outlined,
                            size: 13.w,
                            color: const Color(0xFF082C69),
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            passengerLabel,
                            style: TextStyle(
                              color: const Color(0xFF082C69),
                              fontSize: 11.sp,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 12.h),

                // 2. Time & First Stop (At-a-glance row)
                Row(
                  children: [
                    // Start Time
                    Container(
                      key: const Key('weekly_card_time'),
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8.r),
                        border: Border.all(color: const Color(0xFFF1F5F9)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.access_time_rounded,
                            size: 14.w,
                            color: BgColors.orange,
                          ),
                          SizedBox(width: 6.w),
                          Text(
                            startTime,
                            style: TextStyle(
                              color: const Color(0xFF082C69),
                              fontSize: 13.sp,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 10.w),
                    // First Stop
                    Expanded(
                      child: Container(
                        key: const Key('weekly_card_first_stop'),
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8.r),
                          border: Border.all(color: const Color(0xFFF1F5F9)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 6.w,
                              height: 6.w,
                              decoration: const BoxDecoration(
                                color: Color(0xFF082C69),
                                shape: BoxShape.circle,
                              ),
                            ),
                            SizedBox(width: 6.w),
                            Expanded(
                              child: Text(
                                startPoint,
                                style: TextStyle(
                                  color: const Color(0xFF082C69),
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'Cairo',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(width: 6.w),
                    // Expand/Collapse Chevron Indicator
                    Icon(
                      isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                      color: const Color(0xFF94A3B8),
                      size: 20.w,
                    ),
                  ],
                ),

                // 3. Expanded Section (Reveals end point, duration, status, plate & details button)
                if (isExpanded) ...[
                  SizedBox(height: 14.h),
                  const Divider(height: 1, color: Color(0xFFF1F5F9)),
                  SizedBox(height: 12.h),

                  // Route Destination & Status Badge
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Destination Point
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              width: 8.w,
                              height: 8.w,
                              decoration: const BoxDecoration(
                                color: BgColors.orange,
                                shape: BoxShape.circle,
                              ),
                            ),
                            SizedBox(width: 8.w),
                            Expanded(
                              child: Text(
                                "${isArabic ? 'الوصول إلى: ' : 'To: '}$endPoint",
                                style: TextStyle(
                                  color: const Color(0xFF082C69),
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'Cairo',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 8.w),
                      // Status Badge
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6.w,
                              height: 6.w,
                              decoration: BoxDecoration(
                                color: statusColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            SizedBox(width: 6.w),
                            Text(
                              statusLabel,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 11.sp,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: 12.h),

                  // Info Grid: Duration, Trip ID, Plate Number
                  _buildInfoGrid(trip, startTime, durationStr, plate, isArabic),

                  SizedBox(height: 16.h),

                  // Large Gold CTA Button: "عرض التفاصيل"
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(minHeight: 48),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: BgColors.orange,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        padding: EdgeInsets.symmetric(horizontal: 16.w),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => CurrentTripScreen(selectedTrip: trip),
                          ),
                        );
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            isArabic ? "عرض التفاصيل" : "View Details",
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15.sp,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Icon(
                            isArabic ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                            size: 18.w,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Info Grid for start time, duration, trip ID, and plate number
  Widget _buildInfoGrid(
    Trip trip,
    String startTime,
    String? durationStr,
    String plate,
    bool isArabic,
  ) {
    final List<Widget> items = [];

    // 1. Start Time
    items.add(
      _buildInfoItem(
        icon: Icons.access_time_rounded,
        label: isArabic ? "وقت البدء" : "Start Time",
        value: startTime,
      ),
    );

    // 2. Estimated Duration (only if available)
    if (durationStr != null) {
      items.add(
        _buildInfoItem(
          icon: Icons.timelapse_rounded,
          label: isArabic ? "المدة التقديرية" : "Est. Duration",
          value: durationStr,
        ),
      );
    }

    // 3. Trip ID
    items.add(
      _buildInfoItem(
        icon: Icons.tag_rounded,
        label: isArabic ? "رقم الرحلة" : "Trip ID",
        value: trip.id != null ? "#${trip.id}" : "--",
      ),
    );

    // 4. Plate Number
    items.add(
      _buildInfoItem(
        icon: Icons.directions_bus_outlined,
        label: isArabic ? "رقم اللوحة" : "Plate Number",
        value: plate,
      ),
    );

    // Render as 2-column rows
    final List<Widget> rows = [];
    for (int i = 0; i < items.length; i += 2) {
      if (i + 1 < items.length) {
        rows.add(
          Row(
            children: [
              Expanded(child: items[i]),
              SizedBox(width: 8.w),
              Expanded(child: items[i + 1]),
            ],
          ),
        );
      } else {
        rows.add(
          Row(
            children: [
              Expanded(child: items[i]),
            ],
          ),
        );
      }
      if (i + 2 < items.length) {
        rows.add(SizedBox(height: 8.h));
      }
    }

    return Column(
      children: rows,
    );
  }

  Widget _buildInfoItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16.w, color: const Color(0xFF64748B)),
          SizedBox(width: 6.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: const Color(0xFF94A3B8),
                    fontSize: 10.sp,
                    fontFamily: 'Cairo',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  value,
                  style: TextStyle(
                    color: const Color(0xFF082C69),
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Empty State when selected day has no trips
  Widget _buildEmptyState(BuildContext context, bool isArabic) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 36.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56.w,
            height: 56.w,
            decoration: BoxDecoration(
              color: const Color(0xFF082C69).withValues(alpha: 0.06),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.event_busy_rounded,
              size: 28,
              color: Color(0xFF082C69),
            ),
          ),
          SizedBox(height: 14.h),
          Text(
            isArabic ? "لا توجد رحلات مجدولة لهذا اليوم" : "No trips scheduled for this day",
            style: TextStyle(
              color: const Color(0xFF082C69),
              fontSize: 15.sp,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 6.h),
          Text(
            isArabic
                ? "اختر يوماً آخر من شريط الأيام بالأعلى لعرض الرحلات المجدولة"
                : "Select another day from the bar above to view scheduled trips",
            style: TextStyle(
              color: const Color(0xFF64748B),
              fontSize: 12.sp,
              fontFamily: 'Cairo',
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
