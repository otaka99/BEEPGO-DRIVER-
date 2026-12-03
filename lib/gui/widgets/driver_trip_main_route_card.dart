import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../model/trip.dart';
import '../../utils/tools.dart';

class DriverTripMainRouteCard extends StatelessWidget {
  final Trip trip;
  final String status;
  final String statusLabel;
  final Color statusColor;

  const DriverTripMainRouteCard({
    super.key,
    required this.trip,
    required this.status,
    required this.statusLabel,
    required this.statusColor,
  });

  @override
  Widget build(BuildContext context) {
    final localeStr = Localizations.localeOf(context).languageCode;
    final isArabic = localeStr == 'ar';

    final stops = (trip.plannedTripDetail != null && trip.plannedTripDetail!.isNotEmpty)
        ? trip.plannedTripDetail!
        : null;

    final startPoint = (stops != null && stops.isNotEmpty)
        ? (stops.first.stop?.name ?? (isArabic ? "نقطة الانطلاق" : "Start"))
        : (isArabic ? "نقطة الانطلاق" : "Start");
    final endPoint = (stops != null && stops.isNotEmpty)
        ? (stops.last.stop?.name ?? (isArabic ? "الوجهة" : "Destination"))
        : (isArabic ? "الوجهة" : "Destination");

    // 1. Departure Time
    final firstStopPlannedTime = stops != null && stops.isNotEmpty ? stops.first.plannedTimeStamp : null;
    final departureTime = Tools.formatTripTime(trip.plannedDate, firstStopPlannedTime);

    // 2. Date
    final tripDate = Tools.getTripLocalDate(trip);
    String dateFormatted = "--";
    if (tripDate != null) {
      try {
        dateFormatted = DateFormat('d MMMM yyyy', localeStr).format(tripDate);
      } catch (_) {
        dateFormatted = DateFormat('yyyy-MM-dd').format(tripDate);
      }
    }

    // 3. Plate / Vehicle
    final plateNumber = trip.plateNumber.isNotEmpty && trip.plateNumber != "--" ? trip.plateNumber : null;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF082C69),
            Color(0xFF0B1E43),
          ],
        ),
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF082C69).withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(20.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Trip ID Badge + Status Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.2),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.directions_bus_rounded, size: 14.w, color: const Color(0xFFF5A114)),
                      SizedBox(width: 6.w),
                      Text(
                        trip.id != null ? (isArabic ? "رحلة #${trip.id}" : "Trip #${trip.id}") : (isArabic ? "خط السير" : "Route"),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(
                      color: statusColor.withValues(alpha: 0.4),
                      width: 1,
                    ),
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
                          color: Colors.white,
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

            SizedBox(height: 18.h),

            // Route Section: Origin ← Destination
            Directionality(
              textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      startPoint,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Cairo',
                        height: 1.25,
                      ),
                      maxLines: 2,
                      softWrap: true,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    child: Icon(
                      isArabic ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded,
                      color: const Color(0xFFF5A114),
                      size: 20.w,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      endPoint,
                      textAlign: isArabic ? TextAlign.left : TextAlign.right,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'Cairo',
                        height: 1.25,
                      ),
                      maxLines: 2,
                      softWrap: true,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: 18.h),

            // Divider Line
            Container(
              height: 1,
              color: Colors.white.withValues(alpha: 0.12),
            ),

            SizedBox(height: 14.h),

            // Bottom 3-item Info Row: Departure Time, Date, Plate Number
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // 1. Departure Time
                _buildInfoItem(
                  icon: Icons.access_time_filled_rounded,
                  label: isArabic ? "الانطلاق" : "Departure",
                  value: departureTime,
                ),

                // 2. Date
                _buildInfoItem(
                  icon: Icons.calendar_today_rounded,
                  label: isArabic ? "التاريخ" : "Date",
                  value: dateFormatted,
                ),

                // 3. Plate Number (Clean omission if not available)
                if (plateNumber != null)
                  _buildInfoItem(
                    icon: Icons.pin_drop_rounded,
                    label: isArabic ? "اللوحة" : "Plate",
                    value: plateNumber,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12.w, color: const Color(0xFFF5A114)),
            SizedBox(width: 4.w),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.65),
                fontSize: 10.sp,
                fontFamily: 'Cairo',
              ),
            ),
          ],
        ),
        SizedBox(height: 2.h),
        Text(
          value,
          style: TextStyle(
            color: Colors.white,
            fontSize: 12.sp,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
