import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ezbusdriver/gui/design/bg_design.dart';
import 'package:ezbusdriver/services/service_locator.dart';
import 'package:ezbusdriver/utils/app_theme.dart';
import 'package:ezbusdriver/view_models/this_application_view_model.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:provider/provider.dart';

import '../../model/driver_wallet_transaction_item.dart';
import '../../utils/tools.dart';
import '../../widgets.dart';
import '../languages/language_constants.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  WalletScreenState createState() => WalletScreenState();
}

class WalletScreenState extends State<WalletScreen> {
  ThisApplicationViewModel thisAppModel = serviceLocator<ThisApplicationViewModel>();

  @override
  void initState() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshData();
    });
    super.initState();
  }

  Future<void> _refreshData() async {
    await thisAppModel.getDriverWalletPaymentsEndpoint();
  }

  String _formatCurrency(double? amount) {
    if (amount == null) return "0 جنيه";
    String amountStr = amount.truncateToDouble() == amount
        ? amount.toInt().toString()
        : amount.toStringAsFixed(2);
    
    bool isArabic = Localizations.localeOf(context).languageCode == 'ar';
    if (isArabic) {
      return "$amountStr جنيه";
    } else {
      return "EGP $amountStr";
    }
  }

  String _getTransactionTypeLabel(String type) {
    switch (type) {
      case 'opening_balance':
        return 'رصيد افتتاحي';
      case 'trip_earning':
        return 'رصيد رحلة';
      case 'cash_collected':
        return 'كاش محصل';
      case 'payout':
        return 'دفعة مستلمة';
      case 'adjustment':
        return 'تسوية';
      case 'bonus':
        return 'مكافأة';
      case 'penalty':
        return 'خصم';
      default:
        return 'معاملة';
    }
  }

  String _getTransactionStatusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'قيد الانتظار';
      case 'completed':
        return 'مكتملة';
      case 'failed':
        return 'فشلت';
      case 'cancelled':
        return 'ملغاة';
      default:
        return status;
    }
  }

  Color _getTransactionStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'completed':
        return Colors.green;
      case 'failed':
        return Colors.red;
      case 'cancelled':
        return Colors.grey;
      default:
        return Colors.blue;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leadingWidth: 56,
        leading: const Padding(
          padding: EdgeInsetsDirectional.only(start: 12),
          child: Center(child: BgBackButton()),
        ),
        title: Text(
          translation(context)?.wallet ?? "المحفظة والمدفوعات",
          style: const TextStyle(
            color: AppTheme.beepgoDarkNavy,
            fontSize: 20,
            fontFamily: 'Cairo',
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Consumer<ThisApplicationViewModel>(
        builder: (context, thisApplicationViewModel, child) {
          final summaryLoading = thisApplicationViewModel.walletPaymentsLoadingState.inLoading();
          final summaryError = thisApplicationViewModel.walletPaymentsLoadingState.loadError != null;

          if (summaryLoading && thisApplicationViewModel.driverWalletSummary == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(AppTheme.primary),
                  ),
                  SizedBox(height: 16.h),
                  const Text(
                    "جاري تحميل بيانات المحفظة...",
                    style: TextStyle(color: AppTheme.normalGrey, fontFamily: 'Cairo'),
                  ),
                ],
              ),
            );
          }

          if (summaryError && thisApplicationViewModel.driverWalletSummary == null) {
            return Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.w),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red, size: 60),
                    SizedBox(height: 16.h),
                    const Text(
                      "تعذر تحميل بيانات المحفظة، حاول مرة أخرى",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        color: AppTheme.darkGrey,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: 24.h),
                    ElevatedButton.icon(
                      onPressed: _refreshData,
                      icon: const Icon(Icons.refresh, color: Colors.white),
                      label: const Text(
                        "إعادة المحاولة",
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primary,
                        padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final summary = thisApplicationViewModel.driverWalletSummary;
          final transactions = thisApplicationViewModel.driverWalletTransactions;

          return RefreshIndicator(
            onRefresh: _refreshData,
            color: AppTheme.primary,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Padding(
                padding: EdgeInsets.all(16.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Text(
                      "المحفظة والمدفوعات",
                      style: TextStyle(
                        fontSize: 22.sp,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.beepgoDarkNavy,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      "تابع أرباحك والمدفوعات الخاصة بك",
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: AppTheme.normalGrey,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: 20.h),

                    // Summary Cards
                    if (summary != null)
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        crossAxisSpacing: 12.w,
                        mainAxisSpacing: 12.h,
                        childAspectRatio: 1.35,
                        children: [
                          _buildSummaryCard(
                            title: "الرصيد الحالي",
                            value: _formatCurrency(summary.balance),
                            icon: Icons.account_balance_wallet_outlined,
                            iconColor: AppTheme.primary,
                            bgColor: Colors.white,
                            textColor: AppTheme.beepgoDarkNavy,
                          ),
                          _buildSummaryCard(
                            title: "إجمالي الأرباح",
                            value: _formatCurrency(summary.totalEarnings),
                            icon: Icons.trending_up,
                            iconColor: Colors.green,
                            bgColor: Colors.white,
                            textColor: AppTheme.beepgoDarkNavy,
                          ),
                          _buildSummaryCard(
                            title: "المدفوعات المستلمة",
                            value: _formatCurrency(summary.totalPaid),
                            icon: Icons.payments_outlined,
                            iconColor: Colors.blue,
                            bgColor: Colors.white,
                            textColor: AppTheme.beepgoDarkNavy,
                          ),
                          _buildSummaryCard(
                            title: "الكاش المحصل",
                            value: _formatCurrency(summary.totalCashCollected),
                            icon: Icons.money_outlined,
                            iconColor: Colors.orange,
                            bgColor: Colors.white,
                            textColor: AppTheme.beepgoDarkNavy,
                          ),
                        ],
                      ),

                    SizedBox(height: 24.h),



                    // Transactions Section
                    Text(
                      "سجل المعاملات",
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.beepgoDarkNavy,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    SizedBox(height: 12.h),

                    if (transactions.isEmpty)
                      Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 30.h),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.receipt_long_outlined, size: 60.sp, color: Colors.grey[300]),
                              SizedBox(height: 12.h),
                              Text(
                                "لا توجد معاملات حالياً",
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.darkGrey,
                                  fontFamily: 'Cairo',
                                ),
                              ),
                              SizedBox(height: 6.h),
                              Text(
                                "ستظهر هنا أرباح الرحلات والمدفوعات بعد تنفيذ الرحلات.",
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
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: transactions.length,
                        separatorBuilder: (context, index) => SizedBox(height: 8.h),
                        itemBuilder: (context, index) {
                          final tx = transactions[index];
                          return _buildTransactionItem(tx);
                        },
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSummaryCard({
    required String title,
    required String value,
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required Color textColor,
  }) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.normalGrey,
                  fontFamily: 'Cairo',
                ),
              ),
              Icon(icon, color: iconColor, size: 20.sp),
            ],
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.w800,
              color: textColor,
              fontFamily: 'Cairo',
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildTransactionItem(DriverWalletTransactionItem tx) {
    final isCredit = tx.direction == 'credit';
    final amountSign = isCredit ? '+' : '-';
    final amountColor = isCredit ? Colors.green : Colors.red;

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          )
        ],
        border: Border.all(color: Colors.grey.withOpacity(0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Icon Box
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: amountColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isCredit ? Icons.arrow_upward : Icons.arrow_downward,
              color: amountColor,
              size: 18.sp,
            ),
          ),
          SizedBox(width: 12.w),

          // Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      _getTransactionTypeLabel(tx.type),
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.beepgoDarkNavy,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    if (tx.status.isNotEmpty && tx.status != 'completed') ...[
                      SizedBox(width: 8.w),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: _getTransactionStatusColor(tx.status).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4.r),
                        ),
                        child: Text(
                          _getTransactionStatusLabel(tx.status),
                          style: TextStyle(
                            fontSize: 10.sp,
                            color: _getTransactionStatusColor(tx.status),
                            fontWeight: FontWeight.bold,
                            fontFamily: 'Cairo',
                          ),
                        ),
                      )
                    ]
                  ],
                ),
                if (tx.description.isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  Text(
                    tx.description,
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: AppTheme.normalGrey,
                      fontFamily: 'Cairo',
                    ),
                  ),
                ],
                if (tx.createdAt != null) ...[
                  SizedBox(height: 4.h),
                  Text(
                    tx.createdAt!,
                    style: TextStyle(
                      fontSize: 10.sp,
                      color: Colors.grey[400],
                      fontFamily: 'Cairo',
                    ),
                  ),
                ]
              ],
            ),
          ),

          // Amount
          Text(
            "$amountSign${_formatCurrency(tx.amount)}",
            style: TextStyle(
              fontSize: 15.sp,
              fontWeight: FontWeight.bold,
              color: amountColor,
              fontFamily: 'Cairo',
            ),
          ),
        ],
      ),
    );
  }


}