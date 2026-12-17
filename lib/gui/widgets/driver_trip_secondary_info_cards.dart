import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../model/trip.dart';
import '../../utils/tools.dart';

class DriverTripSecondaryInfoCards extends StatelessWidget {
  final Trip trip;
  final int? expectedPassengersOverride;

  const DriverTripSecondaryInfoCards({
    super.key,
    required this.trip,
    this.expectedPassengersOverride,
  });

  String _getEstimatedDuration(bool isArabic) {
    final stops = trip.plannedTripDetail;
    if (stops != null && stops.length >= 2) {
      final firstTimestamp = stops.first.plannedTimeStamp;
      final lastTimestamp = stops.last.plannedTimeStamp;
      if (firstTimestamp != null && lastTimestamp != null) {
        final startDt = Tools.safeParseTripDateTime(trip.plannedDate, firstTimestamp);
        final endDt = Tools.safeParseTripDateTime(trip.plannedDate, lastTimestamp);

        if (startDt != null && endDt != null && endDt.isAfter(startDt)) {
          final diffMinutes = endDt.difference(startDt).inMinutes;
          if (diffMinutes > 0) {
            return Tools.formatDurationLocalized(diffMinutes, isArabic);
          }
        }
      }
    }
    return isArabic ? "-- دقيقة" : "-- min";
  }

  int _getExpectedPassengers() {
    if (expectedPassengersOverride != null) {
      return expectedPassengersOverride!;
    }

    if (trip.reservedSeats != null && trip.reservedSeats! > 0) {
      return trip.reservedSeats!;
    }

    final byStop = trip.passengersByStop;
    if (byStop != null && byStop.isNotEmpty) {
      int sum = 0;
      for (var s in byStop) {
        sum += (s.passengersCount ?? s.passengers?.length ?? 0);
      }
      if (sum > 0) return sum;
    }

    if (trip.reservedSeats != null) {
      return trip.reservedSeats!;
    }

    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final localeStr = Localizations.localeOf(context).languageCode;
    final isArabic = localeStr == 'ar';

    final durationStr = _getEstimatedDuration(isArabic);
    final passengersCount = _getExpectedPassengers();
    final fare = trip.driverFare;
    final fareStr = (fare != null) ? "${fare.toStringAsFixed(0)} ج.م" : "--";

    return Column(
      children: [
        Row(
          children: [
            // 1. Estimated Duration Card
            Expanded(
              child: _buildCard(
                icon: Icons.timelapse_rounded,
                iconColor: const Color(0xFFF5A114),
                iconBgColor: const Color(0xFFF5A114).withValues(alpha: 0.12),
                title: isArabic ? "المدة المتوقعة" : "Est. Duration",
                value: durationStr,
              ),
            ),
            SizedBox(width: 12.w),
            // 2. Expected Passengers Card (Required - always shown)
            Expanded(
              child: _buildCard(
                icon: Icons.people_alt_rounded,
                iconColor: const Color(0xFF082C69),
                iconBgColor: const Color(0xFF082C69).withValues(alpha: 0.1),
                title: isArabic ? "عدد الركاب المتوقع" : "Expected Passengers",
                value: isArabic
                    ? "$passengersCount راكب"
                    : "$passengersCount ${passengersCount == 1 ? "Passenger" : "Passengers"}",
              ),
            ),
          ],
        ),
        SizedBox(height: 10.h),
        // 3. Driver Trip Fare Card (Requirement 9)
        _buildCard(
          icon: Icons.account_balance_wallet_rounded,
          iconColor: const Color(0xFF16A34A),
          iconBgColor: const Color(0xFF16A34A).withValues(alpha: 0.1),
          title: isArabic ? "أجرة الرحلة" : "Trip Fare",
          value: fareStr,
        ),
      ],
    );
  }

  Widget _buildCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    required String value,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: iconBgColor,
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Icon(icon, color: iconColor, size: 20.w),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: const Color(0xFF64748B),
                    fontSize: 11.sp,
                    fontFamily: 'Cairo',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 2.h),
                Text(
                  value,
                  style: TextStyle(
                    color: const Color(0xFF082C69),
                    fontSize: 13.sp,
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
}
