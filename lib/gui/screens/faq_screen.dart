import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../utils/app_theme.dart';
import '../../view_models/this_application_view_model.dart';
import '../widgets/app_bar.dart';

class FaqScreen extends StatefulWidget {
  const FaqScreen({super.key});

  @override
  State<FaqScreen> createState() => _FaqScreenState();
}

class _FaqScreenState extends State<FaqScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<ThisApplicationViewModel>(context, listen: false).getFaqEndpoint();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.beepgoBackground,
      appBar: buildAppBar(context, "الأسئلة الشائعة"),
      body: Consumer<ThisApplicationViewModel>(
        builder: (context, vm, child) {
          if (vm.faqLoadingState.inLoading()) {
            return const Center(
              child: CircularProgressIndicator(
                color: AppTheme.beepgoAccentYellow,
              ),
            );
          }

          if (vm.faqList.isEmpty) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.w),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.help_outline,
                      size: 80.r,
                      color: AppTheme.normalGrey.withOpacity(0.5),
                    ),
                    SizedBox(height: 16.h),
                    const Text(
                      "لا توجد أسئلة شائعة حالياً",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.beepgoDarkNavy,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: 8.h),
                    const Text(
                      "يرجى مراجعة هذه الصفحة لاحقاً للحصول على إجابات لأكثر الأسئلة تكراراً.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.normalGrey,
                        fontSize: 14,
                        fontFamily: 'Cairo',
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return Directionality(
            textDirection: TextDirection.rtl,
            child: ListView.builder(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
              itemCount: vm.faqList.length,
              itemBuilder: (context, index) {
                final faq = vm.faqList[index];
                return Container(
                  margin: EdgeInsets.only(bottom: 12.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12.r),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.01),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: Theme(
                    data: Theme.of(context).copyWith(
                      dividerColor: Colors.transparent,
                    ),
                    child: ExpansionTile(
                      title: Text(
                        faq.question,
                        style: const TextStyle(
                          color: AppTheme.beepgoDarkNavy,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      iconColor: AppTheme.beepgoAccentYellow,
                      collapsedIconColor: AppTheme.normalGrey,
                      childrenPadding: EdgeInsets.only(left: 16.w, right: 16.w, bottom: 16.h),
                      children: [
                        const Divider(color: AppTheme.veryLightGrey, height: 1, thickness: 1),
                        SizedBox(height: 12.h),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            faq.answer,
                            style: const TextStyle(
                              color: AppTheme.darkGrey,
                              fontSize: 14,
                              height: 1.5,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
