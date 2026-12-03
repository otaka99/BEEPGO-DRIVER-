import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';
import 'package:beepgo_driver/gui/design/bg_design.dart';
import 'package:beepgo_driver/model/my_notification.dart';
import 'package:beepgo_driver/utils/notification_time.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  NotificationsScreenState createState() => NotificationsScreenState();
}

class NotificationsScreenState extends State<NotificationsScreen> {
  static const Color _orangeDark = Color(0xFFB45309);

  @override
  void initState() {
    super.initState();
    final vm = Provider.of<ThisApplicationViewModel>(context, listen: false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      vm.getNotificationsEndpoint();
    });
  }

  String _getNotificationTitle(String message) {
    if (message.contains("رخصة") ||
        message.contains("مستند") ||
        message.contains("وثيقة") ||
        message.contains("المستندات")) {
      return "تنبيه المستندات";
    } else if (message.contains("تبدأ بعد")) {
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

  Widget _getNotificationIcon(String message) {
    IconData iconData;
    Color iconColor;
    Color boxColor;

    if (message.contains("رخصة") ||
        message.contains("مستند") ||
        message.contains("وثيقة") ||
        message.contains("المستندات")) {
      iconData = Icons.badge_outlined;
      iconColor = _orangeDark;
      boxColor = BgColors.orangeSoft;
    } else if (message.contains("تبدأ بعد")) {
      iconData = Icons.access_time_filled;
      iconColor = const Color(0xFF0284C7);
      boxColor = const Color(0xFFE0F2FE);
    } else if (message.contains("التحرك") || message.contains("نقطة الانطلاق")) {
      iconData = Icons.directions_bus_filled;
      iconColor = BgColors.muted;
      boxColor = const Color(0xFFF1F5F9);
    } else if (message.contains("تعديل") || message.contains("موعد")) {
      iconData = Icons.update;
      iconColor = BgColors.muted;
      boxColor = const Color(0xFFF1F5F9);
    } else if (message.contains("كاش") || message.contains("BG-")) {
      iconData = Icons.monetization_on_outlined;
      iconColor = BgColors.success;
      boxColor = BgColors.successSoft;
    } else {
      iconData = Icons.notifications_outlined;
      iconColor = BgColors.muted;
      boxColor = const Color(0xFFF1F5F9);
    }

    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: boxColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Icon(iconData, color: iconColor, size: 20),
      ),
    );
  }

  Widget _buildNotificationRow(
    ThisApplicationViewModel vm,
    MyNotification item,
    int originalIndex,
  ) {
    final isUnseen = item.seen == 0;
    final message = item.message ?? "";
    final title = _getNotificationTitle(message);

    return InkWell(
      onTap: () {
        if (item.seen == 0 && item.id != null) {
          vm.markNotificationEndpoint(originalIndex, item.id!);
        }
      },
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: BgSpacing.cardPad.w,
          vertical: 12.h,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _getNotificationIcon(message),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (isUnseen) ...[
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: BgColors.orange,
                            shape: BoxShape.circle,
                          ),
                        ),
                        SizedBox(width: 6.w),
                      ],
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            color: BgColors.navy,
                            fontSize: 14.sp,
                            fontWeight:
                                isUnseen ? FontWeight.bold : FontWeight.w600,
                            fontFamily: BgText.fontFamily,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    message,
                    style: TextStyle(
                      color: BgColors.muted,
                      fontSize: 13.sp,
                      fontFamily: BgText.fontFamily,
                    ),
                  ),
                  if ((item.createdAt ?? '').trim().isNotEmpty) ...[
                    SizedBox(height: 6.h),
                    buildNotificationTimeText(
                      item.createdAt,
                      TextStyle(
                        color: BgColors.muted2,
                        fontSize: 11.sp,
                        fontFamily: BgText.fontFamily,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupedList(
    ThisApplicationViewModel vm,
    List<MyNotification> notifications,
  ) {
    final parsedEntries = notifications
        .asMap()
        .entries
        .map((e) => (
              index: e.key,
              item: e.value,
              group: NotificationTimeHelper.groupFor(
                NotificationTimeHelper.parse(e.value.createdAt),
              ),
            ))
        .toList();

    final anyParsed = parsedEntries.any((e) => e.group != null);

    if (!anyParsed) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.symmetric(
          horizontal: BgSpacing.screenH.w,
          vertical: 16.h,
        ),
        children: [
          BgCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (int i = 0; i < notifications.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, thickness: 1, color: BgColors.border),
                  _buildNotificationRow(vm, notifications[i], i),
                ],
              ],
            ),
          ),
        ],
      );
    }

    final Map<NotificationTimeGroup, List<({int index, MyNotification item})>>
        grouped = {
      NotificationTimeGroup.today: [],
      NotificationTimeGroup.yesterday: [],
      NotificationTimeGroup.older: [],
    };

    for (final entry in parsedEntries) {
      final g = entry.group ?? NotificationTimeGroup.older;
      grouped[g]!.add((index: entry.index, item: entry.item));
    }

    final children = <Widget>[];
    for (final group in NotificationTimeGroup.values) {
      final items = grouped[group]!;
      if (items.isEmpty) continue;
      if (children.isNotEmpty) {
        children.add(SizedBox(height: 16.h));
      }
      children.add(
        Padding(
          padding: EdgeInsets.only(bottom: 8.h, right: 4.w),
          child: Text(
            NotificationTimeHelper.groupLabel(group),
            style: BgText.section16Bold.copyWith(fontSize: 14.sp),
          ),
        ),
      );
      children.add(
        BgCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (int i = 0; i < items.length; i++) ...[
                if (i > 0)
                  const Divider(height: 1, thickness: 1, color: BgColors.border),
                _buildNotificationRow(vm, items[i].item, items[i].index),
              ],
            ],
          ),
        ),
      );
    }

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.symmetric(
        horizontal: BgSpacing.screenH.w,
        vertical: 16.h,
      ),
      children: children,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Consumer<ThisApplicationViewModel>(
        builder: (context, vm, child) {
          final notifications = vm.notificationsList;
          final isLoading =
              vm.notificationsLoadingState.inLoading() && notifications.isEmpty;
          final isError =
              vm.notificationsLoadingState.loadError == 1 && notifications.isEmpty;

          return Scaffold(
            backgroundColor: BgColors.bg,
            appBar: BgAppBar(
              title: "التنبيهات",
              trailing: TextButton(
                onPressed: vm.unseenNotificationsCount == 0
                    ? null
                    : () => vm.markAllNotificationsAsReadEndpoint(),
                child: Text(
                  "قراءة الكل",
                  style: TextStyle(
                    color: vm.unseenNotificationsCount == 0
                        ? BgColors.muted2
                        : BgColors.navy,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: BgText.fontFamily,
                  ),
                ),
              ),
            ),
            body: RefreshIndicator(
              color: BgColors.navy,
              onRefresh: () async {
                vm.getNotificationsEndpoint();
              },
              child: isLoading
                  ? const Center(
                      child: CircularProgressIndicator(color: BgColors.navy),
                    )
                  : isError
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.symmetric(
                            horizontal: 24.w,
                            vertical: 48.h,
                          ),
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 48,
                              color: BgColors.muted2,
                            ),
                            SizedBox(height: 12.h),
                            Text(
                              "تعذّر تحميل التنبيهات",
                              textAlign: TextAlign.center,
                              style: BgText.section16Bold,
                            ),
                            SizedBox(height: 16.h),
                            BgSecondaryButton(
                              label: "إعادة المحاولة",
                              onPressed: () => vm.getNotificationsEndpoint(),
                            ),
                          ],
                        )
                      : notifications.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: EdgeInsets.symmetric(
                                horizontal: 24.w,
                                vertical: 64.h,
                              ),
                              children: [
                                const Icon(
                                  Icons.notifications_none_rounded,
                                  size: 56,
                                  color: BgColors.muted2,
                                ),
                                SizedBox(height: 12.h),
                                Text(
                                  "لا توجد تنبيهات حالياً",
                                  textAlign: TextAlign.center,
                                  style: BgText.section16Bold,
                                ),
                                SizedBox(height: 6.h),
                                Text(
                                  "هنبلّغك هنا بأي تحديث في رحلاتك أو مستنداتك",
                                  textAlign: TextAlign.center,
                                  style: BgText.caption12Muted
                                      .copyWith(fontSize: 13.sp),
                                ),
                              ],
                            )
                          : _buildGroupedList(vm, notifications),
            ),
          );
        },
      ),
    );
  }
}
