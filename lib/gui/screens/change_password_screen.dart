import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../model/loading_state.dart';
import '../../services/service_locator.dart';
import '../../utils/auth_error_messages.dart';
import '../../view_models/this_application_view_model.dart';
import '../design/bg_design.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final ThisApplicationViewModel _thisAppModel =
      serviceLocator<ThisApplicationViewModel>();
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _thisAppModel.resetPasswordLoadingState = LoadingState();
  }

  Widget _buildStepRow(int number, String text) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6.h),
      child: Row(
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: BgColors.orangeSoft,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: const TextStyle(
                color: BgColors.navy,
                fontSize: 12,
                fontWeight: FontWeight.bold,
                fontFamily: BgText.fontFamily,
              ),
            ),
          ),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              text,
              style: BgText.body14.copyWith(color: BgColors.navy),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: BgColors.bg,
        appBar: const BgAppBar(title: "تغيير كلمة المرور"),
        body: Consumer<ThisApplicationViewModel>(
          builder: (context, vm, child) {
            final email = vm.currentUser?.email?.trim() ?? '';
            final hasEmail = email.isNotEmpty;
            final isLoading = vm.resetPasswordLoadingState.inLoading();
            final hasError = vm.resetPasswordLoadingState.loadError == 1;
            final isSent = _submitted && !isLoading && !hasError;

            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: BgSpacing.screenH.w,
                vertical: 20.h,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: BgColors.orangeSoft,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.lock_reset_rounded,
                        color: BgColors.navy,
                        size: 28,
                      ),
                    ),
                  ),
                  SizedBox(height: 12.h),
                  Text(
                    "هنبعتلك رابط لتغيير كلمة المرور",
                    textAlign: TextAlign.center,
                    style: BgText.section16Bold,
                  ),
                  SizedBox(height: 16.h),
                  BgCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildStepRow(1, "اضغط «إرسال الرابط» تحت"),
                        _buildStepRow(2, "افتح الإيميل اللي هيوصلك من BeepGo"),
                        _buildStepRow(3, "اكتب كلمة المرور الجديدة من الرابط"),
                      ],
                    ),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    "هيتبعت على",
                    style: BgText.body14.copyWith(fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 6.h),
                  Container(
                    height: BgHeights.input,
                    padding: EdgeInsets.symmetric(horizontal: 14.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(BgRadius.input),
                      border: Border.all(color: BgColors.border),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.mail_outline_rounded,
                          color: BgColors.muted,
                          size: 20,
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Text(
                            hasEmail ? email : "غير متوفر",
                            textDirection:
                                hasEmail ? TextDirection.ltr : TextDirection.rtl,
                            textAlign: hasEmail ? TextAlign.left : TextAlign.right,
                            overflow: TextOverflow.ellipsis,
                            style: BgText.body14.copyWith(
                              color: hasEmail ? BgColors.navy : BgColors.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16.h),
                  if (!hasEmail) ...[
                    const BgInfoBanner(
                      variant: BgBannerVariant.info,
                      message: "لا يوجد بريد إلكتروني مسجّل لهذا الحساب.",
                    ),
                    SizedBox(height: 16.h),
                  ],
                  if (hasError) ...[
                    BgInfoBanner(
                      variant: BgBannerVariant.error,
                      message: authErrorToArabic(
                        vm.resetPasswordLoadingState.error,
                      ),
                    ),
                    SizedBox(height: 16.h),
                  ],
                  if (isSent) ...[
                    const BgInfoBanner(
                      variant: BgBannerVariant.success,
                      message:
                          "تم إرسال الرابط — لو ما وصلش خلال دقيقتين اتأكد من مجلد Spam.",
                    ),
                    SizedBox(height: 16.h),
                  ],
                  BgPrimaryButton(
                    label: "إرسال الرابط",
                    icon: Icons.send_rounded,
                    isLoading: isLoading,
                    onPressed: hasEmail
                        ? () {
                            setState(() => _submitted = true);
                            vm.resetPassword(email, context);
                          }
                        : null,
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
