import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:beepgo_driver/utils/config.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:beepgo_driver/model/driver_performance.dart';
import '../languages/l10n/app_localizations.dart';

void showDriverPerformanceBottomSheet(BuildContext context, ThisApplicationViewModel vm) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const DriverPerformanceBottomSheet(),
  );
}

class DriverPerformanceBottomSheet extends StatelessWidget {
  const DriverPerformanceBottomSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return Consumer<ThisApplicationViewModel>(
      builder: (context, vm, child) {
        final isLoading = vm.driverPerformanceLoadingState.inLoading();
        final hasError = vm.driverPerformanceLoadingState.loadError != null;
        final perf = vm.driverPerformance;

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          padding: EdgeInsets.only(
            left: 20.w,
            right: 20.w,
            top: 12.h,
            bottom: MediaQuery.of(context).padding.bottom + 20.h,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle bar
              Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
              SizedBox(height: 16.h),

              // Header: Driver Info
              Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.beepgoDarkNavy.withOpacity(0.1), width: 2),
                    ),
                    child: CircleAvatar(
                      radius: 24.r,
                      backgroundImage: (vm.currentUser?.avatar != null && vm.currentUser!.avatar!.isNotEmpty
                          ? CachedNetworkImageProvider("${Config.serverUrl}${vm.currentUser!.avatar!}")
                          : const AssetImage("assets/images/avatar.png")) as ImageProvider,
                      backgroundColor: AppTheme.veryLightGrey,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vm.currentUser?.name ?? "السائق",
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.beepgoDarkNavy,
                            fontFamily: 'Cairo',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          loc?.myPerformance ?? "أدائي وتقييمي",
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey.shade600,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close_rounded, color: Colors.grey.shade500, size: 22.r),
                  ),
                ],
              ),
              SizedBox(height: 20.h),

              // Content Body
              if (isLoading && perf == null)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 40.h),
                  child: const Center(
                    child: CircularProgressIndicator(color: AppTheme.beepgoAccentYellow),
                  ),
                )
              else if (hasError && perf == null)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 24.h),
                  child: Column(
                    children: [
                      Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 48.r),
                      SizedBox(height: 12.h),
                      Text(
                        loc?.unableToLoadPerformance ?? "تعذر تحميل بيانات الأداء",
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: AppTheme.beepgoDarkNavy,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 16.h),
                      ElevatedButton.icon(
                        onPressed: () => vm.fetchDriverPerformance(force: true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.beepgoDarkNavy,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 10.h),
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(loc?.retryButton ?? "إعادة المحاولة"),
                      ),
                    ],
                  ),
                )
              else
                _buildPerformanceContent(context, perf, loc, vm),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPerformanceContent(
    BuildContext context,
    DriverPerformance? perf,
    AppLocalizations? loc,
    ThisApplicationViewModel vm,
  ) {
    final ratingAvg = perf?.ratingAverage;
    final ratingsCount = perf?.ratingsCount ?? 0;
    final completedTrips = perf?.completedTripsCount ?? 0;
    final lateTrips = perf?.lateTripsCount ?? 0;
    final punctuality = perf?.punctualityPercentage;

    String formattedPunctuality = "--";
    if (punctuality != null) {
      if (punctuality == punctuality.roundToDouble()) {
        formattedPunctuality = "${punctuality.toInt()}%";
      } else {
        formattedPunctuality = "${punctuality.toStringAsFixed(1)}%";
      }
    }

    return Column(
      children: [
        // Hero Rating Card
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(vertical: 20.h, horizontal: 16.w),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFFFFF9E6),
                const Color(0xFFFFF3CC),
              ],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: const Color(0xFFFFE082), width: 1),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.star_rounded, color: const Color(0xFFFFB800), size: 36.r),
                  SizedBox(width: 8.w),
                  Flexible(child: Text(
                    ratingAvg != null ? "${ratingAvg.toStringAsFixed(1)} / 5" : (loc?.noRatingsYet ?? "لا توجد تقييمات بعد"),
                    style: TextStyle(
                      fontSize: ratingAvg != null ? 24.sp : 18.sp,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.beepgoDarkNavy,
                      fontFamily: 'Cairo',
                    ),
                  )),
                ],
              ),
              SizedBox(height: 6.h),
              Text(
                ratingAvg != null
                    ? "$ratingsCount ${loc?.ratings ?? "تقييمات"}"
                    : (loc?.ratingsCount != null ? "${loc?.ratingsCount}: 0" : "0 تقييم"),
                style: TextStyle(
                  fontSize: 13.sp,
                  color: Colors.grey.shade700,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 14.h),

        // Monthly Distance Card (Phase 7)
        Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(vertical: 14.h, horizontal: 16.w),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F4FF),
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: const Color(0xFFC7D2FE), width: 1),
          ),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(10.r),
                decoration: const BoxDecoration(
                  color: Color(0xFF6366F1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.directions_bus_rounded, color: Colors.white, size: 22.r),
              ),
              SizedBox(width: 14.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "المسافة هذا الشهر",
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w500,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      perf?.currentMonthDistanceKm != null
                          ? "${perf!.currentMonthDistanceKm!.toStringAsFixed(1)} كم"
                          : "--",
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.beepgoDarkNavy,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 14.h),

        // Metrics Grid Row
        Row(
          children: [
            // Completed Trips Card
            Expanded(
              child: _buildMetricCard(
                icon: Icons.check_circle_outline_rounded,
                iconColor: const Color(0xFF16A34A),
                bgColor: const Color(0xFFE8F8F0),
                value: "$completedTrips",
                label: loc?.completedTrips ?? "رحلة مكتملة",
              ),
            ),
            SizedBox(width: 10.w),

            // Punctuality Card
            Expanded(
              child: _buildMetricCard(
                icon: Icons.access_time_rounded,
                iconColor: const Color(0xFF0288D1),
                bgColor: const Color(0xFFE1F5FE),
                value: formattedPunctuality,
                label: loc?.punctuality ?? "الالتزام بالمواعيد",
              ),
            ),
            SizedBox(width: 10.w),

            // Late Starts Card
            Expanded(
              child: _buildMetricCard(
                icon: Icons.history_toggle_off_rounded,
                iconColor: const Color(0xFFE65100),
                bgColor: const Color(0xFFFFF3E0),
                value: "$lateTrips",
                label: loc?.lateStarts ?? "مرات التأخير",
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String value,
    required String label,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 14.h, horizontal: 10.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(8.r),
            decoration: BoxDecoration(
              color: bgColor,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 20.r),
          ),
          SizedBox(height: 10.h),
          Text(
            value,
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              color: AppTheme.beepgoDarkNavy,
              fontFamily: 'Cairo',
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 4.h),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.sp,
              color: Colors.grey.shade600,
              fontFamily: 'Cairo',
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
