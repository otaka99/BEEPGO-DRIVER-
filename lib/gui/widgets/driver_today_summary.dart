import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:beepgo_driver/gui/design/bg_design.dart';

class DriverTodaySummary extends StatelessWidget {
  final int todayTripsCount;
  final double todayCash;
  final double? totalRevenue;
  final double? ratingAverage;
  final VoidCallback? onRatingTap;
  final String currency;

  const DriverTodaySummary({
    super.key,
    required this.todayTripsCount,
    required this.todayCash,
    required this.totalRevenue,
    this.ratingAverage,
    this.onRatingTap,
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
    final ratingDisplay =
        ratingAverage != null ? ratingAverage!.toStringAsFixed(1) : "—";

    final cards = [
      _SummaryCardData(
        icon: Icons.directions_bus_outlined,
        iconColor: BgColors.navy,
        iconBgColor: BgColors.infoSoft,
        value: tripsCountDisplay,
        label: "رحلات اليوم",
      ),
      _SummaryCardData(
        icon: Icons.payments_outlined,
        iconColor: BgColors.success,
        iconBgColor: BgColors.successSoft,
        value: "$cashDisplay $currency",
        label: "كاش اليوم",
        valueColor: BgColors.success,
      ),
      _SummaryCardData(
        icon: Icons.account_balance_wallet_outlined,
        iconColor: const Color(0xFFD97706),
        iconBgColor: BgColors.orangeSoft,
        value: "$revenueDisplay $currency",
        label: "الإيرادات",
      ),
      _SummaryCardData(
        icon: Icons.star_rounded,
        iconColor: BgColors.orange,
        iconBgColor: BgColors.orangeSoft,
        value: ratingDisplay,
        label: "تقييمي",
        onTap: onRatingTap,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            "ملخص اليوم",
            style: BgText.section16Bold,
          ),
        ),
        SizedBox(height: 10.h),
        Directionality(
          textDirection: TextDirection.rtl,
          child: SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: cards.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) => _buildSummaryCard(cards[index]),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard(_SummaryCardData data) {
    final card = Container(
      width: 140,
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: BgColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BgColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: data.iconBgColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(data.icon, color: data.iconColor, size: 18),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    data.value,
                    maxLines: 1,
                    style: TextStyle(
                      color: data.valueColor ?? BgColors.navy,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      fontFamily: BgText.fontFamily,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  data.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: BgColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFamily: BgText.fontFamily,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (data.onTap == null) return card;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: data.onTap,
        borderRadius: BorderRadius.circular(14),
        child: card,
      ),
    );
  }
}

class _SummaryCardData {
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;
  final String value;
  final String label;
  final Color? valueColor;
  final VoidCallback? onTap;

  const _SummaryCardData({
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
    required this.value,
    required this.label,
    this.valueColor,
    this.onTap,
  });
}
