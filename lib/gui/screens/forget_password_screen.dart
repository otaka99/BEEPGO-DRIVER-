import 'package:flutter/material.dart';
import 'package:ezbusdriver/services/service_locator.dart';
import 'package:ezbusdriver/utils/app_theme.dart';
import 'package:ezbusdriver/view_models/this_application_view_model.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../widgets/beepgo_auth_widgets.dart';

class ForgetPasswordScreen extends StatefulWidget {
  final Widget? nextScreen;
  const ForgetPasswordScreen(this.nextScreen, {super.key});

  @override
  ForgetPasswordScreenState createState() => ForgetPasswordScreenState();
}

class ForgetPasswordScreenState extends State<ForgetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  String? email;
  bool isLoading = false;
  final List<String> errors = [];

  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  void addError({String? error}) {
    if (!errors.contains(error)) {
      setState(() {
        errors.add(error!);
      });
    }
  }

  void removeError({String? error}) {
    if (errors.contains(error)) {
      setState(() {
        errors.remove(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return BeepGoAuthScaffold(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Back Navigation Arrow pointing left
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  icon: const Icon(
                    Icons.arrow_back,
                    color: AppTheme.beepgoDarkNavy,
                    size: 28,
                  ),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              
              SizedBox(height: 32.h),

              // Squircle Lock Reset Icon Container
              Align(
                alignment: Alignment.topRight,
                child: Container(
                  width: 72.w,
                  height: 72.h,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8EEFF),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: const Icon(
                    Icons.lock_reset_outlined,
                    size: 40,
                    color: AppTheme.beepgoDarkNavy,
                  ),
                ),
              ),

              SizedBox(height: 24.h),

              // Title
              Text(
                "استعادة كلمة المرور",
                style: TextStyle(
                  fontSize: 24.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.beepgoDarkNavy,
                  fontFamily: 'Cairo',
                ),
              ),

              SizedBox(height: 8.h),

              // Subtitle
              Text(
                "أدخل بريدك الإلكتروني وسنرسل لك رابط استعادة كلمة المرور.",
                style: TextStyle(
                  fontSize: 14.sp,
                  color: AppTheme.normalGrey,
                  fontFamily: 'Cairo',
                  height: 1.5,
                ),
              ),

              SizedBox(height: 32.h),

              // Email Field Label
              Text(
                "البريد الإلكتروني",
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.beepgoDarkNavy,
                  fontFamily: 'Cairo',
                ),
              ),

              SizedBox(height: 8.h),

              // Email Input Field (LTR text direction for email, icon suffix on right)
              TextFormField(
                textDirection: TextDirection.ltr,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(
                  color: AppTheme.beepgoDarkNavy,
                  fontFamily: 'Cairo',
                  fontSize: 16,
                ),
                decoration: InputDecoration(
                  hintText: "name@example.com",
                  hintStyle: const TextStyle(
                    color: AppTheme.normalGrey,
                    fontFamily: 'Cairo',
                    fontSize: 14,
                  ),
                  fillColor: Colors.white,
                  filled: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                  suffixIcon: const Icon(Icons.email_outlined, color: AppTheme.normalGrey),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1.5),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    borderSide: const BorderSide(color: AppTheme.beepgoDarkNavy, width: 2.0),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    borderSide: const BorderSide(color: Colors.red, width: 1.5),
                  ),
                  focusedErrorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    borderSide: const BorderSide(color: Colors.red, width: 2.0),
                  ),
                ),
                onSaved: (newValue) => email = newValue,
                onChanged: (value) {
                  if (value.isNotEmpty) {
                    removeError(error: "البريد الإلكتروني مطلوب");
                  }
                  if (AppTheme.emailValidatorRegExp.hasMatch(value)) {
                    removeError(error: "البريد الإلكتروني غير صحيح");
                  }
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    addError(error: "البريد الإلكتروني مطلوب");
                    return "";
                  } else if (!AppTheme.emailValidatorRegExp.hasMatch(value)) {
                    addError(error: "البريد الإلكتروني غير صحيح");
                    return "";
                  }
                  return null;
                },
              ),

              SizedBox(height: 16.h),

              // Error messages list
              if (errors.isNotEmpty) ...[
                Column(
                  children: errors.map((e) => Padding(
                    padding: EdgeInsets.symmetric(vertical: 4.h),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.red, size: 16),
                        SizedBox(width: 8.w),
                        Text(e, style: const TextStyle(color: Colors.red, fontFamily: 'Cairo')),
                      ],
                    ),
                  )).toList(),
                ),
                SizedBox(height: 16.h),
              ],

              // View Model Error indicator
              Consumer<ThisApplicationViewModel>(
                builder: (context, vm, child) {
                  if (vm.resetPasswordLoadingState.loadError == 1) {
                    return Padding(
                      padding: EdgeInsets.only(bottom: 16.h),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.red, size: 16),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              "فشل الإرسال: ${vm.resetPasswordLoadingState.error}",
                              style: const TextStyle(color: Colors.red, fontFamily: 'Cairo'),
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return const SizedBox();
                },
              ),

              SizedBox(height: 16.h),

              // Reset Password Button
              Consumer<ThisApplicationViewModel>(
                builder: (context, vm, child) {
                  return BeepGoPrimaryButton(
                    text: "إرسال رابط الاستعادة",
                    isLoading: vm.resetPasswordLoadingState.inLoading(),
                    onPressed: () {
                      if (_formKey.currentState!.validate()) {
                        _formKey.currentState!.save();
                        vm.resetPassword(email!.trim(), context);
                      }
                    },
                  );
                },
              ),

              SizedBox(height: 24.h),

              // Back to Login Link
              Align(
                alignment: Alignment.center,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    "العودة لتسجيل الدخول",
                    style: TextStyle(
                      color: AppTheme.beepgoDarkNavy,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}