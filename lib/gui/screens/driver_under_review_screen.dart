import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../connection/utils.dart';
import '../../services/service_locator.dart';
import '../languages/language_constants.dart';
import '../widgets/beepgo_auth_widgets.dart';

class DriverUnderReviewScreen extends StatefulWidget {
  const DriverUnderReviewScreen({super.key});

  @override
  DriverUnderReviewScreenState createState() => DriverUnderReviewScreenState();
}

class DriverUnderReviewScreenState extends State<DriverUnderReviewScreen> {
  ThisApplicationViewModel thisApplicationViewModel = serviceLocator<ThisApplicationViewModel>();
  bool isLoading = false;

  @override
  Widget build(BuildContext context) {
    return BeepGoAuthScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(height: 30.h),
          // BeepGo Title Header
          Text(
            "BeepGo",
            style: TextStyle(
              fontSize: 32.sp,
              fontWeight: FontWeight.w900,
              color: AppTheme.beepgoDarkNavy,
              fontFamily: 'Cairo',
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 48.h),
          
          // Image / Illustration (No card/shadow container)
          Image.asset(
            'assets/images/img_account_review.png',
            height: 220.h,
            width: 220.w,
            fit: BoxFit.contain,
          ),
          SizedBox(height: 40.h),
          
          // Title
          Text(
            "حسابك قيد المراجعة",
            style: TextStyle(
              fontSize: 22.sp,
              fontWeight: FontWeight.bold,
              color: AppTheme.beepgoDarkNavy,
              fontFamily: 'Cairo',
            ),
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 16.h),
          
          // Message
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: Text(
              "تم استلام بياناتك ومستنداتك بنجاح. سيقوم فريق BeepGo بمراجعة الحساب وإشعارك فور الموافقة.",
              style: TextStyle(
                fontSize: 15.sp,
                color: AppTheme.normalGrey,
                fontFamily: 'Cairo',
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          
          SizedBox(height: 80.h),
          
          // Primary Action: Refresh Status
          BeepGoPrimaryButton(
            text: "تحديث الحالة",
            isLoading: isLoading,
            icon: const Icon(Icons.refresh_outlined, color: Colors.white, size: 20),
            onPressed: () {
              setState(() {
                isLoading = true;
              });
              thisApplicationViewModel.getDriverDataFromServer().then((_) {
                if (mounted) {
                  setState(() {
                    isLoading = false;
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("تم تحديث حالة الحساب بنجاح", style: TextStyle(fontFamily: 'Cairo')),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              }).catchError((error) {
                if (mounted) {
                  setState(() {
                    isLoading = false;
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("حدث خطأ أثناء تحديث الحالة: $error", style: const TextStyle(fontFamily: 'Cairo')),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              });
            },
          ),
          
          SizedBox(height: 16.h),
          
          // Secondary Action: Logout
          BeepGoSecondaryButton(
            text: "تسجيل الخروج",
            icon: const Icon(Icons.logout_outlined, color: AppTheme.beepgoDarkNavy, size: 20),
            onPressed: () {
              showAlertLogoutDialog(context, thisApplicationViewModel);
            },
          ),
          SizedBox(height: 24.h),
        ],
      ),
    );
  }
}