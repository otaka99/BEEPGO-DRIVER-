import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:beepgo_driver/gui/languages/l10n/app_localizations.dart';
import 'package:beepgo_driver/gui/screens/forget_password_screen.dart';
import 'package:beepgo_driver/utils/keyboard.dart';
import 'package:beepgo_driver/utils/app_theme.dart';
import 'package:beepgo_driver/utils/auth_error_messages.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../connection/utils.dart';
import '../../main.dart';
import '../../model/loading_state.dart';
import '../../services/service_locator.dart';
import '../../view_models/this_application_view_model.dart';
import '../screens/pin_code_verification_screen.dart';
import '../screens/driver_information_entry_screen.dart';
import '../screens/driver_under_review_screen.dart';
import '../screens/sign_up_screen.dart';
import '../widgets/form_error.dart';
import '../widgets/beepgo_auth_widgets.dart';

class SignInWithEmailPasswordForm extends StatefulWidget {
  final Widget? nextScreen;

  const SignInWithEmailPasswordForm(this.nextScreen, {super.key});

  @override
  SignInWithEmailPasswordFormState createState() => SignInWithEmailPasswordFormState();
}

class SignInWithEmailPasswordFormState extends State<SignInWithEmailPasswordForm> {
  final _formKey = GlobalKey<FormState>();
  String? email;
  String? password;
  bool isLoading = false;
  final List<String> errors = [];

  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  bool rememberMe = false;
  bool _isObscure = true;

  @override
  void initState() {
    thisAppModel.signInLoadingState = LoadingState();
    super.initState();
  }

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
      child: Center(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(height: 20.h),
              // Logo inside rounded card
              Container(
                padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.lightGrey, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    )
                  ],
                ),
                child: Image.asset(
                  "assets/images/logo.png",
                  height: 48.h,
                  fit: BoxFit.contain,
                ),
              ),
              SizedBox(height: 24.h),
              // Welcome Text
              Text(
                "مرحباً بعودتك",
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
                "سجل دخولك للبدء في تلقي الرحلات",
                style: TextStyle(
                  color: AppTheme.normalGrey,
                  fontSize: 14.sp,
                  fontFamily: 'Cairo',
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 32.h),

              // White Card for fields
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
                    // Email Field
                    BeepGoTextField(
                      label: "البريد الإلكتروني",
                      hint: "name@example.com",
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

                    // Password Field
                    BeepGoTextField(
                      label: "كلمة المرور",
                      hint: "••••••••",
                      obscureText: _isObscure,
                      textInputAction: TextInputAction.done,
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
                        password = value;
                      },
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          addError(error: AppTheme.kPassNullError);
                          return "";
                        }
                        return null;
                      },
                    ),
                    SizedBox(height: 16.h),

                    // Remember Me & Forgot Password Row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Remember me checkbox
                        Row(
                          children: [
                            SizedBox(
                              width: 24.w,
                              height: 24.h,
                              child: Checkbox(
                                value: rememberMe,
                                activeColor: AppTheme.beepgoDarkNavy,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                onChanged: (value) {
                                  setState(() {
                                    rememberMe = value!;
                                  });
                                },
                              ),
                            ),
                            SizedBox(width: 8.w),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  rememberMe = !rememberMe;
                                });
                              },
                              child: Text(
                                "تذكرني",
                                style: TextStyle(
                                  color: rememberMe ? AppTheme.beepgoDarkNavy : AppTheme.normalGrey,
                                  fontSize: 14.sp,
                                  fontFamily: 'Cairo',
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),

                        // Forget password link
                        GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const ForgetPasswordScreen(null),
                            ),
                          ),
                          child: Text(
                            "نسيت كلمة المرور؟",
                            style: TextStyle(
                              color: AppTheme.beepgoDarkNavy,
                              fontSize: 14.sp,
                              fontFamily: 'Cairo',
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 24.h),

                    // Form errors display
                    if (errors.isNotEmpty) ...[
                      FormError(errors: errors),
                      SizedBox(height: 16.h),
                    ],

                    // Sign In Button
                    BeepGoPrimaryButton(
                      text: "تسجيل الدخول",
                      isLoading: isLoading,
                      onPressed: () {
                        errors.clear();
                        if (_formKey.currentState!.validate()) {
                          _formKey.currentState!.save();
                          KeyboardUtil.hideKeyboard(context);
                          final pendingDeletionMsg =
                              AppLocalizations.of(context)?.accountPendingDeletion ??
                                  'This account is scheduled for deletion and cannot sign in. Permanent deletion completes within 3 days.';
                          setState(() {
                            isLoading = true;
                          });

                          thisAppModel.signIn(email, password).then((token) {
                            if (!mounted || !context.mounted) return;
                            setState(() {
                              isLoading = false;
                            });
                            if (token != null) {
                              thisAppModel.signInLoadingState!.setError(0);
                              thisAppModel.signInLoadingState!.loadState = ScreenState.FINISH;

                              final docState = thisAppModel.driverData.documentReviewState ?? '';
                              final canUseApp = thisAppModel.driverData.canUseDriverApp ?? true;
                              final activeException = thisAppModel.driverData.activeTripException ?? false;
                              final hasRunningTrip = thisAppModel.myTrips.any((t) => t.startedAt != null && t.endedAt == null);

                              if (docState == 'correction_required' || (!canUseApp && !(activeException && hasRunningTrip))) {
                                Navigator.pushAndRemoveUntil(
                                  context,
                                  MaterialPageRoute(builder: (context) => const DriverInformationEntryScreen(isCorrectionMode: true)),
                                  (Route<dynamic> route) => false,
                                );
                              } else if (docState == 'initial_under_review' || docState == 'correction_under_review') {
                                Navigator.pushAndRemoveUntil(
                                  context,
                                  MaterialPageRoute(builder: (context) => const DriverUnderReviewScreen()),
                                  (Route<dynamic> route) => false,
                                );
                              } else if (thisAppModel.settings?.otpRequired == true) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => PinCodeVerificationScreen(
                                      emailAddress: email,
                                      nextScreen: widget.nextScreen,
                                    ),
                                  ),
                                );
                              } else {
                                if (widget.nextScreen != null) {
                                  Navigator.pushAndRemoveUntil(
                                    context,
                                    MaterialPageRoute(builder: (context) => const MyHomePage()),
                                    (Route<dynamic> route) => false,
                                  );
                                } else {
                                  Navigator.pop(context);
                                }
                              }
                            } else {
                              if (thisAppModel.signInLoadingState!.loadError == 1) {
                                errors.clear();
                                final rawErr = thisAppModel.signInLoadingState!.error;
                                final friendlyErr = rawErr == 'account_pending_deletion'
                                    ? pendingDeletionMsg
                                    : authErrorToArabic(rawErr);
                                addError(error: friendlyErr);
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
              // Or divider
              Row(
                children: [
                  Expanded(child: Divider(color: AppTheme.lightGrey, thickness: 1)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    child: Text(
                      "أو",
                      style: TextStyle(
                        color: AppTheme.normalGrey,
                        fontSize: 14.sp,
                      ),
                    ),
                  ),
                  Expanded(child: Divider(color: AppTheme.lightGrey, thickness: 1)),
                ],
              ),
              SizedBox(height: 24.h),

              // Signup Navigation Link
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: "ليس لديك حساب؟ ",
                      style: TextStyle(
                        color: AppTheme.beepgoDarkNavy,
                        fontSize: 16.sp,
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    TextSpan(
                      text: "إنشاء حساب",
                      style: TextStyle(
                        color: AppTheme.beepgoAccentYellow,
                        fontSize: 16.sp,
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.bold,
                      ),
                      recognizer: TapGestureRecognizer()
                        ..onTap = () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => SignUpScreen(widget.nextScreen),
                            ),
                          );
                        },
                    ),
                  ],
                ),
              ),
              SizedBox(height: 32.h),

              // Help Link
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.help_outline,
                    color: AppTheme.normalGrey,
                    size: 20,
                  ),
                  SizedBox(width: 6.w),
                  Text(
                    "بحاجة إلى مساعدة؟",
                    style: TextStyle(
                      color: AppTheme.normalGrey,
                      fontSize: 14.sp,
                      fontFamily: 'Cairo',
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 20.h),
            ],
          ),
        ),
      ),
    );
  }
}
