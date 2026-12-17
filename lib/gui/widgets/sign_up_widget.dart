import 'package:flutter/material.dart';
import 'package:beepgo_driver/gui/design/bg_design.dart';
import 'package:beepgo_driver/gui/widgets/form_error.dart';
import 'package:beepgo_driver/services/service_locator.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:beepgo_driver/utils/auth_error_messages.dart';
import 'package:beepgo_driver/utils/keyboard.dart';
import 'package:beepgo_driver/view_models/this_application_view_model.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import 'beepgo_auth_widgets.dart';
import '../../model/loading_state.dart';

class SignUpForm extends StatefulWidget {
  final Widget? nextScreen;

  const SignUpForm(this.nextScreen, {super.key});

  @override
  SignUpFormState createState() => SignUpFormState();
}

class SignUpFormState extends State<SignUpForm> {
  final _formKey = GlobalKey<FormState>();
  String? email, userName;
  String? password;
  String? confirmPassword;
  final List<String> errors = [];

  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  bool isLoading = false;
  bool _isObscure = true;
  bool _isConfirmObscure = true;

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
  void initState() {
    thisAppModel.signUpLoadingState = LoadingState();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return BeepGoAuthScaffold(
      appBar: const BgAppBar(title: "إنشاء حساب جديد"),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Logo card at the top
            Container(
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.lightGrey, width: 1.5),
              ),
              child: Image.asset(
                "assets/images/logo.png",
                height: 40.h,
                fit: BoxFit.contain,
              ),
            ),
            SizedBox(height: 24.h),
            // Title & Subtitle
            Text(
              "إنشاء حساب سائق",
              style: TextStyle(
                color: AppTheme.beepgoDarkNavy,
                fontSize: 24.sp,
                fontFamily: 'Cairo',
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 8.h),
            Text(
              "املأ البيانات التالية لإنشاء حساب جديد.",
              style: TextStyle(
                color: AppTheme.normalGrey,
                fontSize: 14.sp,
                fontFamily: 'Cairo',
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 32.h),

            // Form container
            Container(
              padding: EdgeInsets.all(24.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  )
                ],
              ),
              child: Column(
                children: [
                  // Full name field
                  BeepGoTextField(
                    label: "الاسم",
                    hint: "الاسم الكامل",
                    prefixIcon: const Icon(
                      Icons.person_outline,
                      color: AppTheme.normalGrey,
                    ),
                    textInputAction: TextInputAction.next,
                    onSaved: (newValue) => userName = newValue,
                    onChanged: (value) {
                      if (value.isNotEmpty) {
                        removeError(error: AppTheme.kNameNullError);
                      }
                      userName = value;
                    },
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        addError(error: AppTheme.kNameNullError);
                        return "";
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 20.h),

                  // Email field
                  BeepGoTextField(
                    label: "البريد الإلكتروني",
                    hint: "example@beepgo.com",
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    prefixIcon: const Icon(
                      Icons.email_outlined,
                      color: AppTheme.normalGrey,
                    ),
                    onSaved: (newValue) => email = newValue,
                    onChanged: (value) {
                      if (value.isNotEmpty) {
                        removeError(error: AppTheme.kEmailNullError);
                      }
                      if (AppTheme.emailValidatorRegExp.hasMatch(value)) {
                        removeError(error: AppTheme.kInvalidEmailError);
                      }
                      email = value;
                    },
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        addError(error: AppTheme.kEmailNullError);
                        return "";
                      } else if (!AppTheme.emailValidatorRegExp.hasMatch(value)) {
                        addError(error: AppTheme.kInvalidEmailError);
                        return "";
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 20.h),

                  // Password field
                  BeepGoTextField(
                    label: "كلمة المرور",
                    hint: "••••••••",
                    obscureText: _isObscure,
                    textInputAction: TextInputAction.next,
                    prefixIcon: const Icon(
                      Icons.lock_outline,
                      color: AppTheme.normalGrey,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _isObscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: AppTheme.normalGrey,
                      ),
                      onPressed: () {
                        setState(() {
                          _isObscure = !_isObscure;
                        });
                      },
                    ),
                    onSaved: (newValue) => password = newValue,
                    onChanged: (value) {
                      if (value.isNotEmpty) {
                        removeError(error: AppTheme.kPassNullError);
                      }
                      if (value.length >= 8) {
                        removeError(error: AppTheme.kShortPassError);
                      }
                      password = value;
                    },
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        addError(error: AppTheme.kPassNullError);
                        return "";
                      } else if (value.length < 8) {
                        addError(error: AppTheme.kShortPassError);
                        return "";
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 20.h),

                  // Confirm password field
                  BeepGoTextField(
                    label: "تأكيد كلمة المرور",
                    hint: "••••••••",
                    obscureText: _isConfirmObscure,
                    textInputAction: TextInputAction.done,
                    prefixIcon: const Icon(
                      Icons.lock_outline,
                      color: AppTheme.normalGrey,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _isConfirmObscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: AppTheme.normalGrey,
                      ),
                      onPressed: () {
                        setState(() {
                          _isConfirmObscure = !_isConfirmObscure;
                        });
                      },
                    ),
                    onSaved: (newValue) => confirmPassword = newValue,
                    onChanged: (value) {
                      if (value.isNotEmpty) {
                        removeError(error: AppTheme.kConfirmPassNullError);
                      }
                      if (value.isNotEmpty && password == value) {
                        removeError(error: AppTheme.kMatchPassError);
                      }
                      confirmPassword = value;
                    },
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        addError(error: AppTheme.kConfirmPassNullError);
                        return "";
                      } else if (password != value) {
                        addError(error: AppTheme.kMatchPassError);
                        return "";
                      }
                      return null;
                    },
                  ),
                  SizedBox(height: 24.h),

                  // Errors check
                  if (errors.isNotEmpty) ...[
                    FormError(errors: errors),
                    SizedBox(height: 16.h),
                  ],

                  // Submit button
                  BeepGoPrimaryButton(
                    text: "إنشاء الحساب",
                    isLoading: isLoading,
                    onPressed: () {
                      errors.clear();
                      if (_formKey.currentState!.validate()) {
                        _formKey.currentState!.save();
                        KeyboardUtil.hideKeyboard(context);
                        setState(() {
                          isLoading = true;
                        });

                        thisAppModel.signUp(userName, email, password).then((token) {
                          if (!mounted || !context.mounted) return;
                          setState(() {
                            isLoading = false;
                          });
                          if (token != null) {
                            if (widget.nextScreen != null) {
                              Navigator.popUntil(context, (route) => route.isFirst);
                            } else {
                              Navigator.pop(context);
                            }
                          } else {
                            if (thisAppModel.signUpLoadingState!.loadError == 1) {
                              errors.clear();
                              addError(
                                error: authErrorToArabic(
                                  thisAppModel.signUpLoadingState!.error,
                                ),
                              );
                            }
                          }
                        });
                      }
                    },
                  ),
                ],
              ),
            ),
            SizedBox(height: 32.h),

            // Already have account link
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: "لديك حساب بالفعل؟ ",
                      style: TextStyle(
                        color: AppTheme.beepgoDarkNavy,
                        fontSize: 16.sp,
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    TextSpan(
                      text: "تسجيل الدخول",
                      style: TextStyle(
                        color: AppTheme.beepgoAccentYellow,
                        fontSize: 16.sp,
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 20.h),
          ],
        ),
      ),
    );
  }
}
