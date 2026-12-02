import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ezbusdriver/gui/design/bg_design.dart';
import 'package:ezbusdriver/utils/config.dart';
import 'package:ezbusdriver/view_models/this_application_view_model.dart';
import 'working_status_sheet.dart';
import 'driver_performance_bottom_sheet.dart';
import '../screens/notifications_screen.dart';
import '../screens/my_profile_screen.dart';

class BeepgoHeader extends StatelessWidget {
  final ThisApplicationViewModel vm;

  const BeepgoHeader({super.key, required this.vm});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return "صباح الخير";
    if (hour < 17) return "مساء النور";
    return "مساء الخير";
  }

  @override
  Widget build(BuildContext context) {
    final isActive = vm.isDriverActive();
    final ratingAvg = vm.driverPerformance?.ratingAverage;
    final String? avatarUrl = (vm.currentUser?.avatar != null &&
            vm.currentUser!.avatar!.isNotEmpty)
        ? "${Config.serverUrl}${vm.currentUser!.avatar!}"
        : null;
    final String driverName = (vm.currentUser?.name != null &&
            vm.currentUser!.name!.trim().isNotEmpty)
        ? vm.currentUser!.name!.trim()
        : "سائق BeepGo";

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Row(
        children: [
          // Right side (in RTL): Avatar + Greeting & Driver Name + optional Rating
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const MyProfileScreen(),
                ),
              );
            },
            child: BgAvatar(
              avatarUrl: avatarUrl,
              name: driverName,
              size: 42.r,
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _greeting(),
                  style: BgText.caption12Muted.copyWith(fontSize: 11.sp),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        driverName,
                        style: BgText.section16Bold.copyWith(fontSize: 15.sp),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (ratingAvg != null) ...[
                      SizedBox(width: 6.w),
                      GestureDetector(
                        onTap: () =>
                            showDriverPerformanceBottomSheet(context, vm),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 6.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            color: BgColors.orangeSoft,
                            borderRadius: BorderRadius.circular(8.r),
                            border: Border.all(
                                color: const Color(0xFFFFE082), width: 1),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.star_rounded,
                                  color: BgColors.orange, size: 14.r),
                              SizedBox(width: 2.w),
                              Text(
                                ratingAvg.toStringAsFixed(1),
                                style: TextStyle(
                                  color: BgColors.navy,
                                  fontSize: 11.sp,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: BgText.fontFamily,
                                ),
                              ),
                            ],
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

          // Left side (in RTL): Working Status + Notification Bell
          GestureDetector(
            onTap: () => showWorkingStatusBottomSheet(context, vm),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: isActive ? BgColors.successSoft : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isActive ? BgColors.success : BgColors.muted,
                    ),
                  ),
                  SizedBox(width: 6.w),
                  Text(
                    isActive ? "نشط" : "غير نشط",
                    style: TextStyle(
                      color: isActive ? BgColors.success : BgColors.muted,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: BgText.fontFamily,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(width: 8.w),

          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const NotificationsScreen(),
                ),
              );
            },
            child: Container(
              padding: EdgeInsets.all(8.w),
              decoration: BoxDecoration(
                color: BgColors.card,
                shape: BoxShape.circle,
                border: Border.all(color: BgColors.border),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(
                    Icons.notifications_outlined,
                    size: 20,
                    color: BgColors.navy,
                  ),
                  if (vm.unseenNotificationsCount > 0)
                    Positioned(
                      top: -1,
                      right: -1,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: BgColors.orange,
                          shape: BoxShape.circle,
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
  }
}
