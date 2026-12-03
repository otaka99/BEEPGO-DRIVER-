import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_driver/gui/design/bg_design.dart';
import 'package:beepgo_driver/utils/config.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'working_status_sheet.dart';
import '../screens/notifications_screen.dart';
import '../screens/my_data_screen.dart';

class BeepgoHeader extends StatelessWidget {
  final ThisApplicationViewModel vm;

  const BeepgoHeader({super.key, required this.vm});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return "صباح الخير";
    return "مساء الخير";
  }

  @override
  Widget build(BuildContext context) {
    final isActive = vm.isDriverActive();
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
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const MyDataScreen(),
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
                Text(
                  driverName,
                  style: BgText.section16Bold.copyWith(fontSize: 15.sp),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          BgStatusIndicator(
            isActive: isActive,
            onTap: () => showWorkingStatusBottomSheet(context, vm),
          ),
          SizedBox(width: 8.w),
          BgIconButton(
            icon: Icons.notifications_outlined,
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
        ],
      ),
    );
  }
}
