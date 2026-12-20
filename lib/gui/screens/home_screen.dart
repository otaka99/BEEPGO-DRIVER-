import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import '../design/bg_design.dart';
import 'package:beepgo_driver/utils/tools.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:beepgo_driver/model/trip.dart';
import '../widgets/beepgo_header.dart';
import '../widgets/working_status_sheet.dart';
import '../widgets/location_gps_warning_card.dart';
import '../widgets/driver_upcoming_trip_card.dart';
import '../widgets/driver_performance_bottom_sheet.dart';
import '../widgets/driver_today_summary.dart';
import '../widgets/driver_today_trips_list.dart';

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  HomeTabState createState() => HomeTabState();
}

class HomeTabState extends State<HomeTab> {
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      thisAppModel.getDriverTripsEndpoint();
      thisAppModel.getNotificationsEndpoint();
      thisAppModel.getDriverWalletPaymentsEndpoint();
      thisAppModel.fetchDriverPerformance();
      thisAppModel.syncReadinessInBackground();
    });
  }

  List<Trip> _filterTripsByDayIndex(List<Trip> allTrips, int dayIndex) {
    final now = DateTime.now();
    final targetDate = DateTime(now.year, now.month, now.day + dayIndex);
    return allTrips.where((trip) {
      if (dayIndex == 0) {
        final isRunning = (trip.startedAt != null || trip.movementStartedAt != null) && trip.endedAt == null;
        if (isRunning) return true;
      }
      final tripDate = Tools.getTripLocalDate(trip);
      return Tools.isSameLocalDate(tripDate, targetDate);
    }).toList();
  }

  double _calculateTodayCash(ThisApplicationViewModel vm) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);

    double totalCash = 0.0;
    for (final tx in vm.driverWalletTransactions) {
      if (tx.type == 'cash_collected' && tx.createdAt != null && tx.amount != null) {
        final dt = DateTime.tryParse(tx.createdAt!);
        if (dt != null) {
          final localDt = dt.isUtc ? dt.toLocal() : dt;
          if (!localDt.isBefore(todayStart) && !localDt.isAfter(todayEnd)) {
            totalCash += tx.amount!;
          }
        }
      }
    }
    return totalCash;
  }

  @override
  Widget build(BuildContext context) {
    final vm = Provider.of<ThisApplicationViewModel>(context);

    return Stack(
      children: [
        Scaffold(
          backgroundColor: AppTheme.beepgoBackground,
          body: SafeArea(
            top: false,
            child: Consumer<ThisApplicationViewModel>(
              builder: (context, vm, child) {
                final now = DateTime.now();

                // Sort operational trips:
                // 1. Currently active/running trip FIRST
                // 2. Upcoming trips chronologically
                final sortedTrips = List<Trip>.from(vm.myTrips);
                sortedTrips.sort((a, b) {
                  final aRunning = (a.startedAt != null || a.movementStartedAt != null) && a.endedAt == null;
                  final bRunning = (b.startedAt != null || b.movementStartedAt != null) && b.endedAt == null;
                  if (aRunning && !bRunning) return -1;
                  if (!aRunning && bRunning) return 1;

                  final dtA = Tools.getTripLocalDateTime(a) ?? DateTime.fromMillisecondsSinceEpoch(0);
                  final dtB = Tools.getTripLocalDateTime(b) ?? DateTime.fromMillisecondsSinceEpoch(0);
                  return dtA.compareTo(dtB);
                });

                // Filter trips for today
                final todayTrips = _filterTripsByDayIndex(sortedTrips, 0);
                final todayTripsCount = todayTrips.length;

                // Calculate today cash and total revenue from real wallet data
                final todayCash = _calculateTodayCash(vm);
                final totalRevenue = vm.driverWalletSummary?.totalEarnings;

                // Determine hero card trip:
                // Priority #1: Active/Running trip
                // Priority #2: Nearest upcoming trip
                Trip? primaryTrip;
                try {
                  primaryTrip = sortedTrips.firstWhere((trip) {
                    if (trip.endedAt != null) return false;
                    if (trip.cancelled == true || trip.isDeleted == true || trip.trashed == true || trip.archived == true) return false;
                    if (trip.status == 'completed' || trip.status == 'cancelled' || trip.status == 'deleted') return false;
                    return (trip.startedAt != null || trip.movementStartedAt != null);
                  });
                } catch (_) {}

                if (primaryTrip == null) {
                  final futureTrips = sortedTrips.where((trip) {
                    if (trip.endedAt != null) return false;
                    if (trip.cancelled == true || trip.isDeleted == true || trip.trashed == true || trip.archived == true) return false;
                    if (trip.status == 'completed' || trip.status == 'cancelled' || trip.status == 'deleted') return false;
                    final tripStartDt = Tools.getTripLocalDateTime(trip);
                    if (tripStartDt == null) return false;
                    return tripStartDt.isAfter(now);
                  }).toList();

                  if (futureTrips.isNotEmpty) {
                    futureTrips.sort((a, b) {
                      final dtA = Tools.getTripLocalDateTime(a)!;
                      final dtB = Tools.getTripLocalDateTime(b)!;
                      return dtA.compareTo(dtB);
                    });
                    primaryTrip = futureTrips.first;
                  }
                }

                final showSummary = vm.isDriverActive() &&
                    !vm.tripsLoadingState.inLoading() &&
                    vm.tripsLoadingState.loadError == null;

                return RefreshIndicator(
                  color: const Color(0xFF082C69),
                  onRefresh: () async {
                    await vm.getDriverDataFromServer();
                    vm.fetchDriverPerformance(force: true);
                    vm.getDriverTripsEndpoint();
                    vm.getNotificationsEndpoint();
                    await vm.getDriverWalletPaymentsEndpoint();
                  },
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 1. Navy header: greeting and today's summary (like the customer home)
                        BeepgoHeader(
                          vm: vm,
                          child: showSummary
                              ? DriverTodaySummary(
                                  onDark: true,
                                  todayTripsCount: todayTripsCount,
                                  todayCash: todayCash,
                                  totalRevenue: totalRevenue,
                                  ratingAverage:
                                      vm.driverPerformance?.ratingAverage,
                                  onRatingTap: () =>
                                      showDriverPerformanceBottomSheet(context, vm),
                                )
                              : null,
                        ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 14.h),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Location GPS Warning Card
                              const LocationGpsWarningCard(),
                              SizedBox(height: 12.h),

                              if (!vm.isDriverActive()) ...[
                                SizedBox(height: 20.h),
                                _buildInactiveEmptyState(vm),
                              ] else ...[
                                // Loading State
                                if (vm.tripsLoadingState.inLoading())
                                  _buildLoadingState()
                                // Error State
                                else if (vm.tripsLoadingState.loadError != null)
                                  _buildErrorState()
                                else ...[
                                  // 2. Upcoming / Active Trip Hero Card (Priority #1 Active, #2 Next)
                                  DriverUpcomingTripCard(
                                    trip: primaryTrip,
                                    vm: vm,
                                  ),
                                  SizedBox(height: 18.h),

                                  // 3. Today's Trips Section (رحلاتك اليوم); with no trip at all
                                  // the empty upcoming card already says so, so it is not repeated
                                  if (todayTrips.isNotEmpty || primaryTrip != null) ...[
                                    DriverTodayTripsList(
                                      trips: todayTrips,
                                      vm: vm,
                                    ),
                                    SizedBox(height: 16.h),
                                  ],
                                ],
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        if (vm.isActionLoading)
          Positioned.fill(
            child: Container(
              color: Colors.black.withValues(alpha: 0.35),
              child: const Center(
                child: CircularProgressIndicator(color: AppTheme.colorSecondary),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildInactiveEmptyState(ThisApplicationViewModel vm) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 36.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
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
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 72.w,
            height: 72.h,
            decoration: const BoxDecoration(
              color: Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Icon(
                Icons.directions_bus_outlined,
                color: Color(0xFF94A3B8),
                size: 36,
              ),
            ),
          ),
          SizedBox(height: 20.h),
          Text(
            "أنت غير نشط حالياً",
            style: TextStyle(
              color: const Color(0xFF082C69),
              fontSize: 17.sp,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            "قم بتفعيل حالتك لعرض الرحلات المسندة إليك.",
            style: TextStyle(
              color: AppTheme.normalGrey,
              fontSize: 13.sp,
              fontFamily: 'Cairo',
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 24.h),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: BgColors.orange,
              minimumSize: Size(double.infinity, 48.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
              elevation: 0,
            ),
            onPressed: () {
              showWorkingStatusBottomSheet(context, vm);
            },
            icon: const Icon(Icons.power_settings_new, color: Colors.white),
            label: Text(
              "تفعيل الحالة الآن",
              style: TextStyle(
                color: Colors.white,
                fontSize: 15.sp,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Container(
      height: 200.h,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF082C69)),
          ),
          SizedBox(height: 16.h),
          Text(
            "جاري تحميل الرحلات والبيانات...",
            style: TextStyle(
              color: const Color(0xFF082C69),
              fontSize: 14.sp,
              fontFamily: 'Cairo',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Container(
      height: 200.h,
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, color: Colors.red, size: 44.w),
          SizedBox(height: 12.h),
          Text(
            "تعذر تحميل الرحلات، حاول مرة أخرى",
            style: TextStyle(
              color: const Color(0xFF082C69),
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              fontFamily: 'Cairo',
            ),
          ),
          SizedBox(height: 12.h),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF082C69),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8.r),
              ),
            ),
            onPressed: () {
              thisAppModel.getDriverTripsEndpoint();
              thisAppModel.getDriverWalletPaymentsEndpoint();
            },
            child: Text(
              "إعادة المحاولة",
              style: TextStyle(
                color: Colors.white,
                fontSize: 13.sp,
                fontFamily: 'Cairo',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
