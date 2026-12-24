import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../utils/app_theme.dart';

/// Visible recovery banner displayed when Navigation SDK initialization or routing fails (D-35).
class NavigationRecoveryBanner extends StatelessWidget {
  final String? errorDetail;
  final bool isRetrying;
  final VoidCallback onRetry;
  final VoidCallback onOpenGoogleMaps;

  const NavigationRecoveryBanner({
    super.key,
    this.errorDetail,
    this.isRetrying = false,
    required this.onRetry,
    required this.onOpenGoogleMaps,
  });

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: const Color(0xFFDC2626), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.18),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline_rounded, color: const Color(0xFFDC2626), size: 22.sp),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    'تعذر تشغيل الملاحة',
                    style: TextStyle(
                      color: const Color(0xFFDC2626),
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ],
            ),
            if (errorDetail != null && errorDetail!.trim().isNotEmpty) ...[
              SizedBox(height: 4.h),
              Text(
                errorDetail!,
                style: TextStyle(
                  color: const Color(0xFF5B6B82),
                  fontSize: 12.sp,
                  fontFamily: 'Cairo',
                ),
              ),
            ],
            SizedBox(height: 10.h),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.gold,
                      disabledBackgroundColor: AppTheme.gold.withValues(alpha: 0.55),
                      elevation: 0,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 8.w),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                    ),
                    onPressed: isRetrying ? null : onRetry,
                    icon: isRetrying
                        ? SizedBox(
                            width: 16.w,
                            height: 16.h,
                            child: const CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Icon(Icons.refresh_rounded, size: 18.sp),
                    label: Text(
                      'إعادة المحاولة',
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.beepgoDarkNavy,
                      side: const BorderSide(color: AppTheme.beepgoDarkNavy, width: 1.5),
                      backgroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 8.w),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                    ),
                    onPressed: onOpenGoogleMaps,
                    icon: Icon(Icons.map_outlined, size: 18.sp),
                    label: Text(
                      'فتح خرائط Google',
                      style: TextStyle(
                        fontSize: 12.sp,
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
      ),
    );
  }
}
