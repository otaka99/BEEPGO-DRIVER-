import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../utils/app_theme.dart';
import '../languages/l10n/app_localizations.dart';
import 'new_conversation_sheet.dart';

class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openNewConversationSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20.r))),
      builder: (context) => const NewConversationSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(isArabic ? Icons.arrow_forward_ios : Icons.arrow_back, color: AppTheme.beepgoDarkNavy),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          loc?.helpAndSupport ?? "المساعدة والدعم",
          style: TextStyle(
            color: AppTheme.beepgoDarkNavy,
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Intro Card & New Conversation Button
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    )
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(10.w),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.support_agent, color: AppTheme.primary, size: 28),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Text(
                            loc?.contactSupportIntro ?? "تواصل مع فريق الدعم للمساعدة في الرحلات أو الحساب أو المركبة.",
                            style: TextStyle(
                              color: AppTheme.normalGrey,
                              fontSize: 13.sp,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16.h),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        minimumSize: Size(double.infinity, 46.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                        elevation: 0,
                      ),
                      onPressed: () => _openNewConversationSheet(context),
                      icon: const Icon(Icons.add_comment_outlined, color: Colors.white, size: 18),
                      label: Text(
                        loc?.startNewConversation ?? "بدء محادثة جديدة",
                        style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Tab Bar
            Container(
              color: Colors.white,
              child: TabBar(
                controller: _tabController,
                indicatorColor: AppTheme.primary,
                labelColor: AppTheme.primary,
                unselectedLabelColor: AppTheme.normalGrey,
                labelStyle: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
                tabs: [
                  Tab(text: loc?.conversations ?? "المحادثات"),
                  Tab(text: loc?.notifications ?? "الإشعارات"),
                ],
              ),
            ),

            // Tab Views (Empty States)
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Conversations Tab (Empty State)
                  Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24.w),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.chat_bubble_outline, size: 60.sp, color: Colors.grey[300]),
                          SizedBox(height: 16.h),
                          Text(
                            loc?.noConversationsYet ?? "لا توجد محادثات حتى الآن",
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.beepgoDarkNavy,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            loc?.startConversationHint ?? "يمكنك بدء محادثة جديدة مع فريق الدعم عند الحاجة.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: AppTheme.normalGrey,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Notifications Tab (Empty State)
                  Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24.w),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.notifications_none_outlined, size: 60.sp, color: Colors.grey[300]),
                          SizedBox(height: 16.h),
                          Text(
                            loc?.noSupportNotifications ?? "لا توجد إشعارات دعم جديدة",
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.beepgoDarkNavy,
                              fontFamily: 'Cairo',
                            ),
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            loc?.supportNotificationsHint ?? "ستظهر ردود وإشعارات الدعم هنا فور وجود تحديثات.",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: AppTheme.normalGrey,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
