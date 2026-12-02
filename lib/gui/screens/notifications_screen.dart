import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:ezbusdriver/utils/app_theme.dart';
import 'package:ezbusdriver/utils/tools.dart';
import 'package:ezbusdriver/view_models/this_application_view_model.dart';
import 'package:ezbusdriver/model/my_notification.dart';
import '../widgets/beepgo_header.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  NotificationsScreenState createState() => NotificationsScreenState();
}

class NotificationsScreenState extends State<NotificationsScreen> {
  // Local list to support seen state toggles for mocks
  List<MyNotification> _localMockNotifications = [];

  @override
  void initState() {
    super.initState();
    _initMocks();
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      vm.getNotificationsEndpoint();
    });
  }

  void _initMocks() {
    _localMockNotifications = [
      MyNotification(
        id: 1,
        seen: 0,
        message: "رحلتك من ميدان لبنان إلى جامعة القاهرة تبدأ بعد ٣٠ دقيقة.",
        createdAt: "منذ ٥ دقائق",
      ),
      MyNotification(
        id: 2,
        seen: 0,
        message: "يرجى بدء التحرك إلى نقطة الانطلاق: ميدان لبنان.",
        createdAt: "منذ ١٥ دقيقة",
      ),
      MyNotification(
        id: 3,
        seen: 1,
        message: "تم تعديل موعد رحلة محطة مترو الجيزة إلى الهرم.",
        createdAt: "منذ ساعتين",
      ),
      MyNotification(
        id: 4,
        seen: 1,
        message: "تم تسجيل ٤ ركاب كاش في الرحلة BG-842.",
        createdAt: "أمس",
      ),
    ];
  }

  String _getNotificationTitle(String message) {
    if (message.contains("تبدأ بعد")) {
      return "اقترب موعد الرحلة";
    } else if (message.contains("التحرك") || message.contains("نقطة الانطلاق")) {
      return "تذكير بالتحرك";
    } else if (message.contains("تعديل") || message.contains("موعد")) {
      return "تم تحديث الرحلة";
    } else if (message.contains("كاش") || message.contains("BG-")) {
      return "تم اعتماد بيانات الكاش";
    }
    return "تنبيه جديد";
  }

  Widget _getNotificationIcon(String message, bool isFirst) {
    IconData iconData;
    Color iconColor;
    Color circleColor;

    if (message.contains("تبدأ بعد")) {
      iconData = Icons.access_time_filled;
      iconColor = const Color(0xFF0284C7); // Blue
      circleColor = const Color(0xFFE0F2FE);
    } else if (message.contains("التحرك") || message.contains("نقطة الانطلاق")) {
      iconData = Icons.directions_bus_filled;
      iconColor = const Color(0xFF64748B); // Grey/Slate
      circleColor = const Color(0xFFF1F5F9);
    } else if (message.contains("تعديل") || message.contains("موعد")) {
      iconData = Icons.update;
      iconColor = const Color(0xFF64748B);
      circleColor = const Color(0xFFF1F5F9);
    } else if (message.contains("كاش") || message.contains("BG-")) {
      iconData = Icons.monetization_on_outlined;
      iconColor = const Color(0xFF00C853); // Green
      circleColor = const Color(0xFFE8F8F0);
    } else {
      iconData = Icons.notifications;
      iconColor = const Color(0xFF64748B);
      circleColor = const Color(0xFFF1F5F9);
    }

    return Container(
      width: 48.w,
      height: 48.h,
      decoration: BoxDecoration(
        color: circleColor,
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Icon(iconData, color: iconColor, size: 24),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.beepgoBackground,
      body: SafeArea(
        child: Consumer<ThisApplicationViewModel>(
          builder: (context, vm, child) {
            // Use real notifications if present, else fallback to mock list
            final apiNotifications = vm.notificationsList;
            final notifications = apiNotifications.isNotEmpty 
                ? apiNotifications 
                : _localMockNotifications;

            return Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Redesigned Header
                  BeepgoHeader(vm: vm),
                  SizedBox(height: 24.h),

                  // Title and "Mark all as read" button
                  Directionality(
                    textDirection: TextDirection.rtl,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "التنبيهات",
                          style: TextStyle(
                            color: AppTheme.beepgoDarkNavy,
                            fontSize: 22.sp,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              for (var item in _localMockNotifications) {
                                item.seen = 1;
                              }
                            });
                            vm.markAllNotificationsAsReadEndpoint();
                          },
                          child: Text(
                            "تحديد الكل كمقروء",
                            style: TextStyle(
                              color: const Color(0xFFFF9F1C),
                              fontSize: 14.sp,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 12.h),

                  // Notifications list
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: () async {
                        vm.getNotificationsEndpoint();
                      },
                      child: ListView.builder(
                        itemCount: notifications.length,
                        itemBuilder: (context, index) {
                          final item = notifications[index];
                          final isFirst = index == 0;
                          final isUnseen = item.seen == 0;
                          final title = _getNotificationTitle(item.message ?? "");

                          return Padding(
                            padding: EdgeInsets.only(bottom: 12.h),
                            child: Directionality(
                              textDirection: TextDirection.rtl,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: isFirst ? const Color(0xFFFFFBF0) : Colors.white,
                                  borderRadius: BorderRadius.circular(16.r),
                                  border: isFirst 
                                      ? Border(
                                          right: BorderSide(
                                            color: const Color(0xFFFF9F1C), 
                                            width: 4.w,
                                          ),
                                        )
                                      : null,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.02),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    )
                                  ],
                                ),
                                child: ListTile(
                                  contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                                  leading: _getNotificationIcon(item.message ?? "", isFirst),
                                  title: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        title,
                                        style: TextStyle(
                                          color: AppTheme.beepgoDarkNavy,
                                          fontSize: 16.sp,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'Cairo',
                                        ),
                                      ),
                                      if (isUnseen)
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFFFF9F1C),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                  subtitle: Padding(
                                    padding: EdgeInsets.only(top: 8.h),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.message ?? "",
                                          style: TextStyle(
                                            color: const Color(0xFF64748B),
                                            fontSize: 14.sp,
                                            fontFamily: 'Cairo',
                                          ),
                                        ),
                                        SizedBox(height: 8.h),
                                        Text(
                                          item.createdAt ?? "",
                                          style: TextStyle(
                                            color: const Color(0xFF94A3B8),
                                            fontSize: 11.sp,
                                            fontFamily: 'Cairo',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  onTap: () {
                                    setState(() {
                                      item.seen = 1;
                                    });
                                    if (apiNotifications.isNotEmpty && item.id != null) {
                                      vm.markNotificationEndpoint(index, item.id!);
                                    }
                                  },
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}