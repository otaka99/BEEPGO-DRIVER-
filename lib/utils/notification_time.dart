import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

enum NotificationTimeGroup { today, yesterday, older }

class NotificationTimeHelper {
  static final DateFormat _inputFormat =
      DateFormat('yyyy-MM-dd hh:mm aa', 'en');

  static const List<String> _arabicMonths = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  static DateTime? parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      return _inputFormat.parseStrict(raw.trim());
    } catch (_) {
      return null;
    }
  }

  static NotificationTimeGroup? groupFor(DateTime? dt, {DateTime? now}) {
    if (dt == null) return null;
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final dateOnly = DateTime(dt.year, dt.month, dt.day);

    if (dateOnly == today) return NotificationTimeGroup.today;
    if (dateOnly == yesterday) return NotificationTimeGroup.yesterday;
    return NotificationTimeGroup.older;
  }

  static String groupLabel(NotificationTimeGroup group) {
    switch (group) {
      case NotificationTimeGroup.today:
        return 'اليوم';
      case NotificationTimeGroup.yesterday:
        return 'أمس';
      case NotificationTimeGroup.older:
        return 'أقدم';
    }
  }

  static String _formatTime12Ar(DateTime dt) {
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour < 12 ? 'ص' : 'م';
    return '$hour12:$minute $period';
  }

  static ({String text, bool isFallbackLtr}) formatDisplay(
    String? raw, {
    DateTime? now,
  }) {
    final dt = parse(raw);
    if (dt == null) {
      return (text: raw?.trim() ?? '', isFallbackLtr: true);
    }

    final current = now ?? DateTime.now();
    final diff = current.difference(dt);
    final group = groupFor(dt, now: current);

    if (group == NotificationTimeGroup.today) {
      if (!diff.isNegative && diff.inMinutes < 1) {
        return (text: 'الآن', isFallbackLtr: false);
      }
      if (!diff.isNegative && diff.inMinutes < 60) {
        return (text: 'منذ ${diff.inMinutes} دقيقة', isFallbackLtr: false);
      }
      return (text: _formatTime12Ar(dt), isFallbackLtr: false);
    }

    if (group == NotificationTimeGroup.yesterday) {
      return (text: 'أمس · ${_formatTime12Ar(dt)}', isFallbackLtr: false);
    }

    return (
      text: '${dt.day} ${_arabicMonths[dt.month - 1]}',
      isFallbackLtr: false,
    );
  }
}

Widget buildNotificationTimeText(String? raw, TextStyle style) {
  final formatted = NotificationTimeHelper.formatDisplay(raw);
  final textWidget = Text(formatted.text, style: style);
  if (formatted.isFallbackLtr) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: textWidget,
    );
  }
  return textWidget;
}
