import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:beepgo_driver/model/trip.dart';
import 'package:beepgo_driver/utils/tools.dart';
import '../design/bg_design.dart';
import 'package:beepgo_driver/utils/time_utils.dart';
import 'package:beepgo_driver/utils/navigation_launcher_helper.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:beepgo_driver/connection/all_apis.dart';
import '../screens/current_trip_screen.dart';
import 'trip_action_countdown_button.dart';
import '../languages/l10n/app_localizations.dart';

class DriverUpcomingTripCard extends StatelessWidget {
  final Trip? trip;
  final ThisApplicationViewModel vm;

  const DriverUpcomingTripCard({
    super.key,
    required this.trip,
    required this.vm,
  });

  @override
  Widget build(BuildContext context) {
    if (trip == null) {
      return _buildEmptyUpcomingCard();
    }
    return _buildUpcomingCard(context, trip!);
  }

  Widget _buildEmptyUpcomingCard() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF082C69).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsetsDirectional.fromSTEB(16.w, 16.h, 12.w, 12.h),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 3.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5A114),
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        child: Text(
                          "رحلتك القادمة",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                      SizedBox(height: 10.h),
                      Text(
                        "لا توجد رحلة قادمة حالياً",
                        style: TextStyle(
                          color: const Color(0xFF082C69),
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        "أنت في انتظار إسناد رحلات قادمة جديدة",
                        style: TextStyle(
                          color: const Color(0xFF64748B),
                          fontSize: 12.5.sp,
                          fontFamily: 'Cairo',
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                Image.asset(
                  'assets/images/microbus.png',
                  width: 104.w,
                  height: 78.h,
                  fit: BoxFit.contain,
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8FC),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(20.r),
                bottomRight: Radius.circular(20.r),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.refresh_rounded, size: 16.sp, color: const Color(0xFF082C69)),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    "اسحب الشاشة لأسفل لتحديث رحلاتك",
                    style: TextStyle(
                      color: const Color(0xFF082C69),
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpcomingCard(BuildContext context, Trip currentTrip) {
    final firstStop = (currentTrip.plannedTripDetail != null &&
            currentTrip.plannedTripDetail!.isNotEmpty)
        ? currentTrip.plannedTripDetail!.first
        : null;
    final lastStop = (currentTrip.plannedTripDetail != null &&
            currentTrip.plannedTripDetail!.isNotEmpty)
        ? currentTrip.plannedTripDetail!.last
        : null;

    final startPoint = firstStop?.stop?.name ?? "--";
    final endPoint = lastStop?.stop?.name ?? "--";

    final localDate = Tools.getTripLocalDate(currentTrip);
    String dateDisplay = "";
    if (localDate != null) {
      try {
        dateDisplay = DateFormat('EEEE d MMMM', 'ar').format(localDate);
      } catch (_) {
        dateDisplay = DateFormat('EEEE d MMMM').format(localDate);
      }
    }
    final plannedTime = Tools.formatTripTime(
      currentTrip.plannedDate,
      firstStop?.plannedTimeStamp,
    );

    final status = vm.getTripStatus(
      currentTrip.id!,
      currentTrip.plannedDate,
      firstStop?.plannedTimeStamp,
    );

    final isMovementStarted = currentTrip.movementStartedAt != null ||
        currentTrip.startedAt != null ||
        status == 'moving_to_stop';

    // Start Moving eligibility (30-minute rule or lifecycle.canStartNow)
    bool isStartEligible = false;
    final now = TimeUtils.egyptNow();
    final tripStart = Tools.safeParseTripDateTime(
      currentTrip.plannedDate,
      firstStop?.plannedTimeStamp,
    );

    final lifecycle = currentTrip.lifecycle;
    if (isMovementStarted) {
      isStartEligible = true;
    } else if (lifecycle != null && lifecycle.canStartNow) {
      isStartEligible = true;
    } else if (tripStart != null) {
      final diff = tripStart.difference(now);
      if (diff.inMinutes <= 30) {
        isStartEligible = true;
      }
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF082C69).withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Accent / Badge Bar
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              decoration: BoxDecoration(
                color: const Color(0xFF082C69).withValues(alpha: 0.04),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(18.r),
                  topRight: Radius.circular(18.r),
                ),
                border: const Border(
                  bottom: BorderSide(color: Color(0xFFF1F5F9), width: 1),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 8.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: BgColors.orange,
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Text(
                          "الرحلة القادمة",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ),
                      if (currentTrip.id != null) ...[
                        SizedBox(width: 8.w),
                        Text(
                          "رحلة #${currentTrip.id}",
                          style: TextStyle(
                            color: const Color(0xFF082C69),
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (status == 'moving_to_stop' || isMovementStarted)
                    Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: 8.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F8F0),
                        borderRadius: BorderRadius.circular(6.r),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: Color(0xFF16A34A),
                              shape: BoxShape.circle,
                            ),
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            "جارية الآن",
                            style: TextStyle(
                              color: const Color(0xFF16A34A),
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
            ),

            Padding(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Schedule Risk Warning Banner (if present)
                  if (currentTrip.scheduleRiskStatus == 'at_risk') ...[
                    Container(
                      margin: EdgeInsets.only(bottom: 12.h),
                      padding: EdgeInsets.symmetric(
                          horizontal: 12.w, vertical: 8.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(8.r),
                        border: Border.all(color: const Color(0xFFF97316)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber_rounded,
                              color: Color(0xFFEA580C), size: 18),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              currentTrip.scheduleRiskReason ??
                                  "معرضة للتعارض",
                              style: TextStyle(
                                color: const Color(0xFFC2410C),
                                fontSize: 12.sp,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Route Display: Start Point -> End Point
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF082C69),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                SizedBox(width: 8.w),
                                Expanded(
                                  child: Text(
                                    startPoint,
                                    style: TextStyle(
                                      color: const Color(0xFF061B40),
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.w700,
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
                            Padding(
                              padding: EdgeInsets.only(right: 3.w),
                              child: Container(
                                width: 2,
                                height: 16.h,
                                color: const Color(0xFFCBD5E1),
                              ),
                            ),
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: BgColors.orange,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                SizedBox(width: 8.w),
                                Expanded(
                                  child: Text(
                                    endPoint,
                                    style: TextStyle(
                                      color: const Color(0xFF061B40),
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.w700,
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
                          ],
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: 16.h),

                  // Meta Box: Date, Time, Vehicle, Plate
                  Container(
                    padding: EdgeInsets.symmetric(
                        horizontal: 12.w, vertical: 10.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10.r),
                      border: Border.all(color: const Color(0xFFF1F5F9)),
                    ),
                    // date/time on its own line (wraps on narrow phones), chips below
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Date & Time
                        Row(
                          children: [
                            const Icon(Icons.access_time,
                                size: 16, color: Color(0xFF082C69)),
                            SizedBox(width: 6.w),
                            Expanded(
                              child: Text(
                                dateDisplay.isNotEmpty
                                    ? "$dateDisplay | $plannedTime"
                                    : plannedTime,
                                style: TextStyle(
                                  color: const Color(0xFF082C69),
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8.h),
                        Wrap(
                          spacing: 6.w,
                          runSpacing: 6.h,
                          children: [
                            if (currentTrip.driverFare != null && currentTrip.driverFare! > 0) ...[
                              Container(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 8.w, vertical: 3.h),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0FDF4),
                                  borderRadius: BorderRadius.circular(6.r),
                                  border: Border.all(color: const Color(0xFF86EFAC)),
                                ),
                                child: Text(
                                  "${currentTrip.driverFare!.toStringAsFixed(0)} ج.م",
                                  style: TextStyle(
                                    color: const Color(0xFF166534),
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'Cairo',
                                  ),
                                ),
                              ),
                            ],
                            // Plate badge
                            Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 8.w, vertical: 3.h),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6.r),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Text(
                                currentTrip.plateNumber,
                                style: TextStyle(
                                  color: const Color(0xFF082C69),
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 16.h),

                  // Buttons Section:
                  // If Start Moving is eligible: [ عرض الرحلة ] [ بدء التحرك / الملاحة ]
                  // If NOT eligible yet: only [ عرض الرحلة ]
                  _buildActionButtons(
                    context,
                    currentTrip,
                    status,
                    isStartEligible,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButtons(
    BuildContext context,
    Trip currentTrip,
    String status,
    bool isStartEligible,
  ) {
    final detailsBtn = OutlinedButton(
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: Color(0xFF082C69), width: 1.5),
        minimumSize: Size(double.infinity, 46.h),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
      ),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => CurrentTripScreen(selectedTrip: currentTrip),
          ),
        );
      },
      child: Text(
        "عرض الرحلة",
        style: TextStyle(
          color: const Color(0xFF082C69),
          fontSize: 14.sp,
          fontWeight: FontWeight.bold,
          fontFamily: 'Cairo',
        ),
      ),
    );

    final canPreTripNav = status != 'moving_to_stop' &&
        NavigationLauncherHelper.canLaunchPreTripToFirstStop(currentTrip);
    final Widget? preTripStartNavBtn = canPreTripNav
        ? Padding(
            padding: EdgeInsets.only(top: 10.h),
            child: SizedBox(
              width: double.infinity,
              height: 44.h,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: const Color(0xFFF0FDF4),
                  side: const BorderSide(color: Color(0xFF16A34A), width: 1.4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
                onPressed: () {
                  NavigationLauncherHelper.launchPreTripToFirstStop(currentTrip);
                },
                icon: Icon(
                  Icons.directions_rounded,
                  size: 18.sp,
                  color: const Color(0xFF15803D),
                ),
                label: Text(
                  "روح لنقطة البداية",
                  style: TextStyle(
                    color: const Color(0xFF15803D),
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ),
          )
        : null;

    if (!isStartEligible) {
      // Show View Trip + optional pre-trip navigation to starting stop (D-36)
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          detailsBtn,
          if (preTripStartNavBtn != null) preTripStartNavBtn,
        ],
      );
    }

    final actionBtn = TripActionCountdownButton(
      trip: currentTrip,
      status: status,
      onPressed: () async {
        final isMovementStarted = currentTrip.movementStartedAt != null ||
            currentTrip.startedAt != null ||
            status == 'moving_to_stop';

        if (isMovementStarted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => CurrentTripScreen(
                selectedTrip: currentTrip,
                initialNavigationActive: true,
              ),
            ),
          );
        } else {
          if (vm.isGpsBlocked) {
            vm.checkLocationAndPermissionStatus(requestIfDenied: true);
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    AppLocalizations.of(context)?.locationRequiredForTrip ??
                        "تشغيل الموقع مطلوب لاستمرار الرحلة",
                    style: const TextStyle(fontFamily: 'Cairo'),
                  ),
                  backgroundColor: Colors.redAccent,
                ),
              );
            }
            return;
          }
          try {
            bool success = await vm.startTripRedesign(currentTrip.id!);
            if (success) {
              vm.updateTripStatus(currentTrip.id!, 'moving_to_stop');
              if (context.mounted) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => CurrentTripScreen(
                      selectedTrip: currentTrip,
                      initialNavigationActive: true,
                    ),
                  ),
                );
              }
            }
          } catch (e) {
            if (!context.mounted) return;
            if (e is ApiException) {
              if (e.code == 'DRIVER_ALREADY_ON_ACTIVE_TRIP') {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text("لا يمكن بدء الرحلة",
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontFamily: 'Cairo')),
                    content: const Text(
                        "لديك رحلة أخرى قيد التنفيذ. يجب إنهاء الرحلة الحالية أولًا.",
                        textAlign: TextAlign.right,
                        style: TextStyle(fontFamily: 'Cairo')),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text("موافق",
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo')),
                      ),
                    ],
                  ),
                );
              } else if (e.code == 'DRIVER_DOCUMENTS_REJECTED') {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(e.message,
                        style: const TextStyle(fontFamily: 'Cairo')),
                    backgroundColor: Colors.red,
                  ),
                );
                await vm.getDriverDataFromServer();
              } else {
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text("تنبيه",
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontFamily: 'Cairo')),
                    content: Text(e.message,
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontFamily: 'Cairo')),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text("موافق",
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontFamily: 'Cairo')),
                      ),
                    ],
                  ),
                );
              }
            } else {
              String msg = e.toString().replaceAll("Exception: ", "");
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(msg,
                      style: const TextStyle(fontFamily: 'Cairo')),
                  backgroundColor: Colors.red,
                ),
              );
            }
          }
        }
      },
      onLateStartRequested: () async {
        final res = await vm.sendLateStartRequest(currentTrip.id!);
        if (context.mounted) {
          if (res['success'] == true) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                    "تم إرسال طلب البدء المتأخر بنجاح وقيد مراجعة الإدارة",
                    style: TextStyle(fontFamily: 'Cairo')),
                backgroundColor: Colors.orange,
              ),
            );
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                    res['message']?.toString() ??
                        "تعذر إرسال طلب البدء المتأخر",
                    style: const TextStyle(fontFamily: 'Cairo')),
                backgroundColor: Colors.red,
              ),
            );
          }
        }
      },
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: detailsBtn),
            SizedBox(width: 12.w),
            Expanded(child: actionBtn),
          ],
        ),
        if (preTripStartNavBtn != null) preTripStartNavBtn,
      ],
    );
  }
}
