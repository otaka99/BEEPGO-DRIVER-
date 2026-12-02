import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class DriverTodaySummary extends StatelessWidget {
  final int todayTripsCount;
  final double todayCash;
  final double? totalRevenue;
  final String currency;

  const DriverTodaySummary({
    super.key,
    required this.todayTripsCount,
    required this.todayCash,
    required this.totalRevenue,
    this.currency = "ج.م",
  });

  String _formatAmount(double amount) {
    if (amount.truncateToDouble() == amount) {
      return amount.toInt().toString();
    } else {
      return amount.toStringAsFixed(1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final revenue = totalRevenue ?? 0.0;
    final tripsCountDisplay = todayTripsCount.toString();
    final cashDisplay = _formatAmount(todayCash);
    final revenueDisplay = _formatAmount(revenue);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Title
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            "ملخص اليوم",
            style: TextStyle(
              color: const Color(0xFF082C69),
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              fontFamily: 'Cairo',
            ),
          ),
        ),
        SizedBox(height: 10.h),

        // 3 Cards Row
        Directionality(
          textDirection: TextDirection.rtl,
          child: Row(
            children: [
              // Card 1: رحلات اليوم
              Expanded(
                child: _buildSummaryCard(
                  icon: Icons.directions_bus_outlined,
                  iconColor: const Color(0xFF082C69),
                  iconBgColor: const Color(0xFFEBF3FF),
                  value: tripsCountDisplay,
                  unit: "رحلة",
                  label: "رحلات اليوم",
                ),
              ),
              SizedBox(width: 8.w),

              // Card 2: كاش اليوم
              Expanded(
                child: _buildSummaryCard(
                  icon: Icons.payments_outlined,
                  iconColor: const Color(0xFF059669),
                  iconBgColor: const Color(0xFFECFDF5),
                  value: cashDisplay,
                  unit: currency,
                  label: "كاش اليوم",
                  valueColor: const Color(0xFF059669),
                ),
              ),
              SizedBox(width: 8.w),

              // Card 3: إجمالي الإيرادات
              Expanded(
                child: _buildSummaryCard(
                  icon: Icons.account_balance_wallet_outlined,
                  iconColor: const Color(0xFFD97706),
                  iconBgColor: const Color(0xFFFFFBEB),
                  value: revenueDisplay,
                  unit: currency,
                  label: "إجمالي الإيرادات",
                  valueColor: const Color(0xFF082C69),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String value,
    required String unit,
    required String label,
    Color? valueColor,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.015),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Icon Container
          Container(
            padding: EdgeInsets.all(7.w),
            decoration: BoxDecoration(
              color: iconBgColor,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 20.sp),
          ),
          SizedBox(height: 8.h),

          // Value and Unit
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    color: valueColor ?? const Color(0xFF082C69),
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'Cairo',
                  ),
                ),
                SizedBox(width: 3.w),
                Text(
                  unit,
                  style: TextStyle(
                    color: const Color(0xFF64748B),
                    fontSize: 10.sp,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Cairo',
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 4.h),

          // Label
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                color: const Color(0xFF64748B),
                fontSize: 11.sp,
                fontWeight: FontWeight.w600,
                fontFamily: 'Cairo',
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
