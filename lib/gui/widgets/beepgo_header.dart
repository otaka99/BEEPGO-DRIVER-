import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ezbusdriver/utils/config.dart';
import 'package:ezbusdriver/view_models/this_application_view_model.dart';
import 'working_status_sheet.dart';
import 'driver_performance_bottom_sheet.dart';
import '../screens/notifications_screen.dart';
import '../screens/my_profile_screen.dart';

class BeepgoHeader extends StatelessWidget {
  final ThisApplicationViewModel vm;

  const BeepgoHeader({super.key, required this.vm});

  @override
  Widget build(BuildContext context) {
    final isActive = vm.isDriverActive();
    final ratingAvg = vm.driverPerformance?.ratingAverage;
    final String ratingText =
        ratingAvg != null ? ratingAvg.toStringAsFixed(1) : "--";

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Driver Avatar + Rating Badge Row
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Driver Avatar (Profile/Account action)
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const MyProfileScreen(),
                    ),
                  );
                },
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      )
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 20.r,
                    backgroundImage: const AssetImage("assets/images/avatar.png"),
                    foregroundImage: (vm.currentUser?.avatar != null &&
                            vm.currentUser!.avatar!.isNotEmpty)
                        ? NetworkImage(
                            "${Config.serverUrl}${vm.currentUser!.avatar!}")
                        : null,
                    onForegroundImageError: (_, __) {},
                    backgroundColor: const Color(0xFFF1F5F9),
                  ),
                ),
              ),
              SizedBox(width: 8.w),

              // Rating Badge
              GestureDetector(
                onTap: () => showDriverPerformanceBottomSheet(context, vm),
                child: Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 8.w, vertical: 5.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(10.r),
                    border:
                        Border.all(color: const Color(0xFFFFE082), width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.star_rounded,
                          color: const Color(0xFFFFB800), size: 16.r),
                      SizedBox(width: 4.w),
                      Text(
                        ratingText,
                        style: TextStyle(
                          color: const Color(0xFF5D4037),
                          fontSize: 12.sp,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // BeepGo Brand
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                "assets/images/logo.png",
                height: 24.h,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
              SizedBox(width: 6.w),
              Text(
                "BeepGo",
                style: TextStyle(
                  color: const Color(0xFF082C69),
                  fontSize: 21.sp,
                  fontWeight: FontWeight.w900,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
          ),

          // Actions: Working Status + Notification
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Working Status Badge
              GestureDetector(
                onTap: () => showWorkingStatusBottomSheet(context, vm),
                child: Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: isActive
                        ? const Color(0xFFE8F8F0)
                        : const Color(0xFFF1F5F9),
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
                          color: isActive
                              ? const Color(0xFF00C853)
                              : const Color(0xFF64748B),
                        ),
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        isActive ? "نشط" : "غير نشط",
                        style: TextStyle(
                          color: isActive
                              ? const Color(0xFF00C853)
                              : const Color(0xFF64748B),
                          fontSize: 11.sp,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: 8.w),

              // Notification Action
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
                  padding: EdgeInsets.all(7.w),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(
                        Icons.notifications_outlined,
                        size: 20,
                        color: Color(0xFF082C69),
                      ),
                      if (vm.unseenNotificationsCount > 0)
                        Positioned(
                          top: -1,
                          right: -1,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Color(0xFFF5A114),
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
        ],
      ),
    );
  }
}
