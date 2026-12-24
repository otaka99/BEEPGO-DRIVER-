import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/utils/tools.dart';
import '../design/bg_design.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import '../screens/current_trip_screen.dart';

class DriverTodayTripsList extends StatelessWidget {
  final List<Trip> trips;
  final ThisApplicationViewModel vm;

  const DriverTodayTripsList({
    super.key,
    required this.trips,
    required this.vm,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    "رحلاتك اليوم",
                    style: TextStyle(
                      color: const Color(0xFF082C69),
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFF082C69),
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Text(
                      "${trips.length}",
                      style: TextStyle(
                        color: const Color(0xFF082C69),
                        fontSize: 11.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: 10.h),

          // Trips List or Empty State
          if (trips.isEmpty)
            _buildEmptyState()
          else
            _buildTripsContainer(context),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 30.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.event_busy_outlined,
            color: const Color(0xFF94A3B8),
            size: 32.sp,
          ),
          SizedBox(height: 10.h),
          Text(
            "لا توجد رحلات اليوم",
            style: TextStyle(
              color: const Color(0xFF64748B),
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTripsContainer(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.015),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16.r),
        child: ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: trips.length,
          separatorBuilder: (context, index) => const Divider(
            height: 1,
            thickness: 1,
            color: Color(0xFFF1F5F9),
          ),
          itemBuilder: (context, index) {
            final trip = trips[index];
            return _buildTripRow(context, trip, index);
          },
        ),
      ),
    );
  }

  Widget _buildTripRow(BuildContext context, Trip trip, int index) {
    final firstStop = (trip.plannedTripDetail != null && trip.plannedTripDetail!.isNotEmpty)
        ? trip.plannedTripDetail!.first
        : null;
    final lastStop = (trip.plannedTripDetail != null && trip.plannedTripDetail!.isNotEmpty)
        ? trip.plannedTripDetail!.last
        : null;

    final startPoint = firstStop?.stop?.name ?? "--";
    final endPoint = lastStop?.stop?.name ?? "--";
    final timeStr = Tools.formatTripTime(trip.plannedDate, firstStop?.plannedTimeStamp);

    final status = vm.getTripStatus(trip.id!, trip.plannedDate, firstStop?.plannedTimeStamp);
    final isCompleted = status == 'completed' || trip.endedAt != null;
    final isMoving = status == 'moving_to_stop' || trip.startedAt != null;

    Color statusColor = const Color(0xFF64748B);
    String statusText = "مجدولة";
    if (isCompleted) {
      statusColor = const Color(0xFF16A34A);
      statusText = "مكتملة";
    } else if (isMoving) {
      statusColor = BgColors.orange;
      statusText = "جارية";
    }

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => CurrentTripScreen(selectedTrip: trip),
          ),
        );
      },
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        child: Row(
          children: [
            // Time Badge
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                timeStr,
                style: TextStyle(
                  color: const Color(0xFF082C69),
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
              ),
            ),
            SizedBox(width: 12.w),

            // Route: Start -> End
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(
                        child: Text(
                          startPoint,
                          style: TextStyle(
                            color: const Color(0xFF061B40),
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                            height: 1.25,
                          ),
                          maxLines: 2,
                          softWrap: true,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 3.h),
                        child: const Icon(
                          Icons.arrow_back, // in RTL this points from right to left
                          size: 14,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          endPoint,
                          style: TextStyle(
                            color: const Color(0xFF061B40),
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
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
                  if (trip.id != null) ...[
                    SizedBox(height: 2.h),
                    Text(
                      "رحلة #${trip.id} • ${trip.plateNumber}${trip.driverFare != null && trip.driverFare! > 0 ? ' • ${trip.driverFare!.toStringAsFixed(0)} ج.م' : ''}",
                      style: TextStyle(
                        color: const Color(0xFF94A3B8),
                        fontSize: 11.sp,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Status indicator pill
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6.r),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  SizedBox(width: 4.w),
                  Text(
                    statusText,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 10.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 6.w),

            // Navigation chevron
            const Icon(
              Icons.chevron_left, // points inward in RTL
              color: Color(0xFFCBD5E1),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
