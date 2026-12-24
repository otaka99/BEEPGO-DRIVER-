import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';

import 'package:fluttertoast/fluttertoast.dart';

void showWorkingStatusBottomSheet(BuildContext context, ThisApplicationViewModel vm) {
  final isActive = vm.isDriverActive();
  
  if (isActive && !vm.canGoInactive) {
    String msg = vm.inactiveBlockReason ?? "لا يمكنك تغيير حالتك إلى غير نشط لوجود رحلة مجدولة لك اليوم.";
    Fluttertoast.showToast(
      msg: msg,
      toastLength: Toast.LENGTH_LONG,
      gravity: ToastGravity.BOTTOM,
      backgroundColor: AppTheme.beepgoDarkNavy,
      textColor: Colors.white,
    );
    return;
  }
  
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
        ),
        padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 24.h),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Drag handle
              Container(
                width: 48.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
              SizedBox(height: 24.h),
              
              // Icon based on status
              Container(
                width: 64.w,
                height: 64.h,
                decoration: BoxDecoration(
                  color: isActive ? const Color(0xFFF1F5F9) : const Color(0xFFE8F8F0),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(
                    isActive ? Icons.nightlight_round : Icons.power_settings_new,
                    color: isActive ? const Color(0xFF475569) : const Color(0xFF16A34A),
                    size: 32,
                  ),
                ),
              ),
              SizedBox(height: 24.h),
              
              Text(
                isActive ? "هل تريد تغيير حالتك إلى غير نشط؟" : "هل تريد تغيير حالتك إلى نشط؟",
                style: TextStyle(
                  color: AppTheme.beepgoDarkNavy,
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'Cairo',
                ),
              ),
              SizedBox(height: 12.h),
              Text(
                isActive 
                    ? "قد لا يتم إسناد رحلات جديدة لك أثناء عدم النشاط." 
                    : "سيتم تفعيل حالتك لاستقبال الرحلات المسندة.",
                style: TextStyle(
                  color: AppTheme.normalGrey,
                  fontSize: 14.sp,
                  fontFamily: 'Cairo',
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 24.h),
              
              // Confirm button
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.beepgoDarkNavy,
                  minimumSize: Size(double.infinity, 50.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  elevation: 0,
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  vm.updateDriverWorkingStatus(isActive ? 'inactive' : 'active', context: context);
                },
                child: Text(
                  "تأكيد",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
              SizedBox(height: 12.h),
              
              // Cancel button
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.5),
                  minimumSize: Size(double.infinity, 50.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  "إلغاء",
                  style: TextStyle(
                    color: AppTheme.normalGrey,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
