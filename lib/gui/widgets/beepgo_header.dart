import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_driver/gui/design/bg_design.dart';
import 'package:beepgo_driver/utils/config.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'working_status_sheet.dart';
import 'driver_navy_header.dart';
import '../screens/notifications_screen.dart';
import '../screens/my_data_screen.dart';

/// Home header: navy hero with the logo, working status and notifications, the
/// greeting, and [child] (today's summary) under it.
class BeepgoHeader extends StatelessWidget {
  final ThisApplicationViewModel vm;
  final Widget? child;

  const BeepgoHeader({super.key, required this.vm, this.child});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return "صباح الخير";
    return "مساء الخير";
  }

  @override
  Widget build(BuildContext context) {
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
      child: DriverNavyHeader(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            DriverHeaderTopBar(actions: driverHeaderActions(context, vm)),
            SizedBox(height: 16.h),
            Row(
              children: [
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const MyDataScreen(),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: const BoxDecoration(
                      color: BgColors.orange,
                      shape: BoxShape.circle,
                    ),
                    child: BgAvatar(
                      avatarUrl: avatarUrl,
                      name: driverName,
                      size: 46.r,
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _greeting(),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 13.sp,
                          fontFamily: BgText.fontFamily,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        driverName,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 19.sp,
                          fontWeight: FontWeight.bold,
                          fontFamily: BgText.fontFamily,
                          height: 1.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (child != null) ...[
              SizedBox(height: 16.h),
              child!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Working status pill and notifications bell for the navy header.
List<Widget> driverHeaderActions(BuildContext context, ThisApplicationViewModel vm) {
  return [
    BgStatusIndicator(
      isActive: vm.isDriverActive(),
      onDark: true,
      onTap: () => showWorkingStatusBottomSheet(context, vm),
    ),
    BgIconButton(
      icon: Icons.notifications_outlined,
      onDark: true,
      showBadge: vm.unseenNotificationsCount > 0,
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const NotificationsScreen(),
          ),
        );
      },
    ),
  ];
}
