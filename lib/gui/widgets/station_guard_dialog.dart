import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:beepgo_driver/utils/station_workflow_helper.dart';
import '../languages/l10n/app_localizations.dart';

class StationGuardDialog extends StatelessWidget {
  final String code; // 'STOP_PASSENGERS_PENDING' | 'STOP_CASH_COLLECTION_PENDING'
  final String message;
  final int? count;
  final StationBlockerSummary? blockerSummary;
  final VoidCallback onViewAction;

  const StationGuardDialog({
    super.key,
    required this.code,
    required this.message,
    this.count,
    this.blockerSummary,
    required this.onViewAction,
  });

  static Future<void> show(
    BuildContext context, {
    required String code,
    required String message,
    int? count,
    StationBlockerSummary? blockerSummary,
    required VoidCallback onViewAction,
  }) {
    return showDialog(
      context: context,
      builder: (ctx) => StationGuardDialog(
        code: code,
        message: message,
        count: count,
        blockerSummary: blockerSummary,
        onViewAction: onViewAction,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final summary = blockerSummary ??
        StationBlockerSummary.fromResponse({
          'code': code,
          'message': message,
          if (code == StationBlockerSummary.codeAlightingPending && count != null)
            'alighting_pending_count': count,
          if (code == StationBlockerSummary.codePassengersPending && count != null)
            'pending_count': count,
          if (code == StationBlockerSummary.codeCashCollectionPending && count != null)
            'uncollected_cash_count': count,
        });

    final hasAlighting = summary.hasAlightingPending;
    final hasPassengers = summary.hasPassengersPending;
    final hasMultiple = summary.hasMultipleBlockers;

    final String titleText;
    final String actionText;
    final IconData headerIcon;
    final Color primaryColor;

    if (hasMultiple) {
      titleText = 'لا يمكن الانتقال للمحطة التالية';
      actionText = 'مراجعة ركاب المحطة';
      headerIcon = Icons.warning_amber_rounded;
      primaryColor = const Color(0xFFDC2626);
    } else if (hasAlighting) {
      titleText = 'يرجى تأكيد نزول الركاب أولاً';
      actionText = 'عرض ركاب النزول';
      headerIcon = Icons.directions_walk_rounded;
      primaryColor = AppTheme.beepgoDarkNavy;
    } else if (hasPassengers) {
      titleText = l10n?.cantLeaveStopYet ?? 'لا يمكنك مغادرة المحطة بعد';
      actionText = l10n?.viewPendingPassengers ?? 'عرض الركاب المنتظرين';
      headerIcon = Icons.person_search_rounded;
      primaryColor = const Color(0xFFF5A114);
    } else {
      titleText = l10n?.cashCollectionPending ?? 'يوجد مبالغ نقدية لم يتم تحصيلها بعد';
      actionText = l10n?.viewOutstandingPayments ?? 'عرض المبالغ المستحقة';
      headerIcon = Icons.monetization_on_outlined;
      primaryColor = const Color(0xFFDC2626);
    }

    final reasons = summary.reasons.isNotEmpty
        ? summary.reasons
        : [StationBlockerReason(code: code, message: message, count: count)];

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      contentPadding: EdgeInsets.all(20.w),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              headerIcon,
              color: primaryColor,
              size: 36.sp,
            ),
          ),
          SizedBox(height: 16.h),
          Text(
            titleText,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppTheme.beepgoDarkNavy,
              fontSize: 17.sp,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),
          SizedBox(height: 12.h),
          ...reasons.map((reason) {
            final isCashReason =
                reason.code == StationBlockerSummary.codeCashCollectionPending;
            final isAlightingReason =
                reason.code == StationBlockerSummary.codeAlightingPending;
            final reasonColor = isCashReason
                ? const Color(0xFFDC2626)
                : (isAlightingReason
                    ? AppTheme.beepgoDarkNavy
                    : const Color(0xFFF5A114));
            final reasonBg = isCashReason
                ? const Color(0xFFFEF2F2)
                : (isAlightingReason
                    ? const Color(0xFFEEF1F6)
                    : const Color(0xFFFFF4E5));
            final reasonIcon = isCashReason
                ? Icons.payments_outlined
                : (isAlightingReason
                    ? Icons.directions_walk_rounded
                    : Icons.people_outline_rounded);

            return Container(
              width: double.infinity,
              margin: EdgeInsets.only(bottom: 8.h),
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
              decoration: BoxDecoration(
                color: reasonBg,
                borderRadius: BorderRadius.circular(14.r),
                border: Border.all(color: reasonColor.withValues(alpha: 0.35)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(reasonIcon, color: reasonColor, size: 18.sp),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          reason.message,
                          style: TextStyle(
                            color: AppTheme.beepgoDarkNavy,
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'Cairo',
                          ),
                        ),
                        if ((reason.count ?? 0) > 0 || (reason.amount ?? 0) > 0) ...[
                          SizedBox(height: 4.h),
                          Text(
                            _formatReasonMeta(reason, l10n),
                            style: TextStyle(
                              color: reasonColor,
                              fontSize: 12.sp,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
          SizedBox(height: 12.h),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    "إغلاق",
                    style: TextStyle(
                      color: AppTheme.normalGrey,
                      fontSize: 14.sp,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    onViewAction();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.gold,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                    padding: EdgeInsets.symmetric(vertical: 12.h),
                  ),
                  child: Text(
                    actionText,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatReasonMeta(StationBlockerReason reason, AppLocalizations? l10n) {
    final parts = <String>[];
    if ((reason.count ?? 0) > 0) {
      if (reason.code == StationBlockerSummary.codeAlightingPending) {
        parts.add('${reason.count} ركاب بانتظار تأكيد النزول');
      } else if (reason.code == StationBlockerSummary.codePassengersPending) {
        parts.add('${reason.count} ${l10n?.pending ?? 'معلق'}');
      } else {
        parts.add('${reason.count} ركاب');
      }
    }
    if ((reason.amount ?? 0) > 0) {
      parts.add(formatStationAmount(reason.amount!));
    }
    return parts.join(' — ');
  }
}
