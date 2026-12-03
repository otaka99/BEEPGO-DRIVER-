import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart' show DateFormat;

class DriverDiagnosticsStatusBar extends StatelessWidget {
  final bool isConnected;
  final DateTime? lastSyncAt;
  final String versionLabel;

  const DriverDiagnosticsStatusBar({
    super.key,
    required this.isConnected,
    this.lastSyncAt,
    this.versionLabel = '',
  });

  static String formatConnectivityLabel(bool isConnected) {
    return isConnected ? 'متصل' : 'غير متصل';
  }

  static String formatLastSyncLabel(DateTime? lastSyncAt) {
    if (lastSyncAt == null) {
      return 'آخر مزامنة: --';
    }
    return 'آخر مزامنة: ${DateFormat('HH:mm').format(lastSyncAt)}';
  }

  @override
  Widget build(BuildContext context) {
    final connectivityText = formatConnectivityLabel(isConnected);
    final lastSyncText = formatLastSyncLabel(lastSyncAt);
    final dotColor = isConnected ? const Color(0xFF16A34A) : const Color(0xFFDC2626);
    final bgColor = isConnected ? const Color(0xFFF8FAFC) : const Color(0xFFFEF2F2);
    final borderColor = isConnected ? const Color(0xFFE2E8F0) : const Color(0xFFFECACA);

    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: 10.h),
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: 6.w),
          Flexible(
            flex: 0,
            child: Text(
              connectivityText,
              style: TextStyle(
                color: isConnected ? const Color(0xFF166534) : const Color(0xFF991B1B),
                fontSize: 11.sp,
                fontWeight: FontWeight.bold,
                fontFamily: 'Cairo',
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 6.w),
            child: Text(
              '•',
              style: TextStyle(
                color: const Color(0xFF94A3B8),
                fontSize: 11.sp,
              ),
            ),
          ),
          Expanded(
            child: Text(
              lastSyncText,
              style: TextStyle(
                color: const Color(0xFF475569),
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
                fontFamily: 'Cairo',
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (versionLabel.trim().isNotEmpty) ...[
            SizedBox(width: 6.w),
            Flexible(
              flex: 0,
              child: Text(
                'v${versionLabel.trim()}',
                style: TextStyle(
                  color: const Color(0xFF64748B),
                  fontSize: 10.sp,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'Cairo',
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
