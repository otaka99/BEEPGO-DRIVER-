import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../model/trip.dart';
import '../../utils/tools.dart';

class DriverRouteTimelineWidget extends StatelessWidget {
  final Trip trip;
  final int currentStopIndex;
  final String tripStatus;

  const DriverRouteTimelineWidget({
    super.key,
    required this.trip,
    required this.currentStopIndex,
    required this.tripStatus,
  });

  String _formatEstimatedStopTime(String? plannedTimeStamp, String? plannedDate) {
    if (plannedTimeStamp == null || plannedTimeStamp.isEmpty) return "--";
    final timeStr = Tools.formatTripTime(plannedDate, plannedTimeStamp);
    if (timeStr == "--") return "--";
    return "~ $timeStr";
  }

  @override
  Widget build(BuildContext context) {
    final localeStr = Localizations.localeOf(context).languageCode;
    final isArabic = localeStr == 'ar';

    final stops = trip.plannedTripDetail;
    if (stops == null || stops.isEmpty) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(20.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Center(
          child: Text(
            isArabic ? "لا توجد محطات مسجلة لهذه الرحلة" : "No stops registered for this trip",
            style: TextStyle(
              color: const Color(0xFF64748B),
              fontSize: 13.sp,
              fontFamily: 'Cairo',
            ),
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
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
      padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 18.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(6.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFF082C69).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Icon(Icons.alt_route_rounded, size: 18.w, color: const Color(0xFF082C69)),
                  ),
                  SizedBox(width: 8.w),
                  Text(
                    isArabic ? "خط السير" : "Route Timeline",
                    style: TextStyle(
                      color: const Color(0xFF082C69),
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  isArabic ? "${stops.length} محطات" : "${stops.length} Stops",
                  style: TextStyle(
                    color: const Color(0xFF64748B),
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),

          SizedBox(height: 18.h),

          // Timeline Stops List
          ...List.generate(stops.length, (index) {
            final stopDetail = stops[index];
            final stopName = stopDetail.stop?.name ?? (isArabic ? "محطة ${index + 1}" : "Stop ${index + 1}");
            final estimatedTime = _formatEstimatedStopTime(stopDetail.plannedTimeStamp, trip.plannedDate);

            final isFirst = index == 0;
            final isLast = index == stops.length - 1;
            final isSkipped = stopDetail.isSkipped;

            // D-4 / D-31 Stop State Resolution
            final isVisited = !isSkipped && (stopDetail.isDeparted || (index < currentStopIndex && !stopDetail.isArrived));
            final isCurrentArrived = !isSkipped && !isVisited && (stopDetail.isArrived || (index == currentStopIndex && tripStatus == 'at_stop'));
            final isCurrent = !isSkipped && !isVisited && index == currentStopIndex;

            // Check if upcoming stop has booked boarders (D-4)
            int stopBoardersCount = 0;
            if (!isSkipped && !isVisited && !isCurrentArrived && trip.passengersByStop != null) {
              for (final pbs in trip.passengersByStop!) {
                if (pbs.stopId == stopDetail.stopId || pbs.stopId == stopDetail.id) {
                  stopBoardersCount += pbs.passengersCount ?? (pbs.passengers?.length ?? 0);
                }
              }
            }
            final hasBoarders = stopBoardersCount > 0;

            // Indicator Colors & Icons per Directive D-4
            Color indicatorBg;
            Color indicatorBorder;
            Widget indicatorIcon;
            BoxShadow? indicatorShadow;

            if (isSkipped) {
              // 1. D-02 Skipped Stop (preserved)
              indicatorBg = const Color(0xFFFEF3C7);
              indicatorBorder = const Color(0xFFD97706);
              indicatorIcon = Icon(Icons.alt_route, size: 12.w, color: const Color(0xFFD97706));
            } else if (isVisited) {
              // 2. D-4: Visited stops keep their check icon in neutral grey
              indicatorBg = const Color(0xFFF1F5F9);
              indicatorBorder = const Color(0xFF94A3B8);
              indicatorIcon = Icon(Icons.check, size: 12.w, color: const Color(0xFF64748B));
            } else if (isCurrentArrived) {
              // 3. D-4: Current arrived stop = Blue
              indicatorBg = const Color(0xFF0284C7);
              indicatorBorder = const Color(0xFF0369A1);
              indicatorIcon = Icon(Icons.location_on, size: 11.w, color: Colors.white);
              indicatorShadow = BoxShadow(
                color: const Color(0xFF0284C7).withValues(alpha: 0.35),
                blurRadius: 6,
                offset: const Offset(0, 2),
              );
            } else if (hasBoarders) {
              // 4. D-4: Upcoming stop with booked boarders = Green marker
              indicatorBg = const Color(0xFF16A34A);
              indicatorBorder = const Color(0xFF15803D);
              indicatorIcon = Icon(Icons.person, size: 11.w, color: Colors.white);
              indicatorShadow = BoxShadow(
                color: const Color(0xFF16A34A).withValues(alpha: 0.35),
                blurRadius: 6,
                offset: const Offset(0, 2),
              );
            } else if (isCurrent) {
              // Active En-route Current Stop (Moving to stop)
              indicatorBg = const Color(0xFFF5A114);
              indicatorBorder = const Color(0xFFF5A114);
              indicatorIcon = Container(
                width: 6.w,
                height: 6.w,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              );
              indicatorShadow = BoxShadow(
                color: const Color(0xFFF5A114).withValues(alpha: 0.35),
                blurRadius: 6,
                offset: const Offset(0, 2),
              );
            } else if (isFirst) {
              // Origin Stop (Gold)
              indicatorBg = const Color(0xFFF5A114);
              indicatorBorder = const Color(0xFFF5A114);
              indicatorIcon = Container(
                width: 6.w,
                height: 6.w,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              );
            } else if (isLast) {
              // Destination Stop (Navy)
              indicatorBg = const Color(0xFF082C69);
              indicatorBorder = const Color(0xFF082C69);
              indicatorIcon = Icon(Icons.flag_rounded, size: 11.w, color: Colors.white);
            } else {
              // Neutral Intermediate Stop
              indicatorBg = Colors.white;
              indicatorBorder = const Color(0xFFCBD5E1);
              indicatorIcon = Container(
                width: 5.w,
                height: 5.w,
                decoration: const BoxDecoration(
                  color: Color(0xFF94A3B8),
                  shape: BoxShape.circle,
                ),
              );
            }

            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Timeline Node & Connecting Line
                  Column(
                    children: [
                      Container(
                        width: 20.w,
                        height: 20.w,
                        decoration: BoxDecoration(
                          color: indicatorBg,
                          shape: BoxShape.circle,
                          border: Border.all(color: indicatorBorder, width: 2),
                          boxShadow: [
                            if (indicatorShadow != null) indicatorShadow,
                          ],
                        ),
                        child: Center(child: indicatorIcon),
                      ),
                      if (!isLast)
                        Expanded(
                          child: Container(
                            width: 2.w,
                            color: isVisited ? const Color(0xFF94A3B8) : const Color(0xFFE2E8F0),
                          ),
                        ),
                    ],
                  ),

                  SizedBox(width: 12.w),

                  // Stop Details & Timing
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: isLast ? 0 : 20.h),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        stopName,
                                        style: TextStyle(
                                          color: (isVisited || isSkipped)
                                              ? const Color(0xFF94A3B8)
                                              : const Color(0xFF082C69),
                                          fontSize: 14.sp,
                                          fontWeight: (isCurrent || isCurrentArrived || isFirst || isLast)
                                              ? FontWeight.bold
                                              : FontWeight.w600,
                                          fontFamily: 'Cairo',
                                          height: 1.25,
                                          decoration: (isVisited || isSkipped)
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                        maxLines: 2,
                                        softWrap: true,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (isSkipped) ...[
                                      SizedBox(width: 6.w),
                                      Container(
                                        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEF3C7),
                                          borderRadius: BorderRadius.circular(4.r),
                                          border: Border.all(color: const Color(0xFFF59E0B), width: 0.7),
                                        ),
                                        child: Text(
                                          isArabic ? "متخطاة" : "Skipped",
                                          style: TextStyle(
                                            color: const Color(0xFFB45309),
                                            fontSize: 10.sp,
                                            fontWeight: FontWeight.bold,
                                            fontFamily: 'Cairo',
                                          ),
                                        ),
                                      ),
                                    ] else if (isCurrentArrived) ...[
                                      SizedBox(width: 6.w),
                                      Container(
                                        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE0F2FE),
                                          borderRadius: BorderRadius.circular(4.r),
                                          border: Border.all(color: const Color(0xFF0284C7), width: 0.7),
                                        ),
                                        child: Text(
                                          isArabic ? "وصلت" : "Arrived",
                                          style: TextStyle(
                                            color: const Color(0xFF0284C7),
                                            fontSize: 10.sp,
                                            fontWeight: FontWeight.bold,
                                            fontFamily: 'Cairo',
                                          ),
                                        ),
                                      ),
                                    ] else if (hasBoarders) ...[
                                      SizedBox(width: 6.w),
                                      Container(
                                        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFDCFCE7),
                                          borderRadius: BorderRadius.circular(4.r),
                                          border: Border.all(color: const Color(0xFF16A34A), width: 0.7),
                                        ),
                                        child: Text(
                                          isArabic ? "$stopBoardersCount ركاب" : "$stopBoardersCount boarders",
                                          style: TextStyle(
                                            color: const Color(0xFF16A34A),
                                            fontSize: 10.sp,
                                            fontWeight: FontWeight.bold,
                                            fontFamily: 'Cairo',
                                          ),
                                        ),
                                      ),
                                    ] else if (isCurrent) ...[
                                      SizedBox(width: 6.w),
                                      Container(
                                        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF5A114).withValues(alpha: 0.15),
                                          borderRadius: BorderRadius.circular(4.r),
                                        ),
                                        child: Text(
                                          isArabic ? "الحالية" : "Current",
                                          style: TextStyle(
                                            color: const Color(0xFFD97706),
                                            fontSize: 10.sp,
                                            fontWeight: FontWeight.bold,
                                            fontFamily: 'Cairo',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: 8.w),
                          // Estimated Time
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(6.r),
                              border: Border.all(color: const Color(0xFFF1F5F9)),
                            ),
                            child: Text(
                              estimatedTime,
                              style: TextStyle(
                                color: (isFirst || isCurrent || isCurrentArrived)
                                    ? const Color(0xFF0284C7)
                                    : (isVisited ? const Color(0xFF94A3B8) : const Color(0xFF082C69)),
                                fontSize: 12.sp,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
