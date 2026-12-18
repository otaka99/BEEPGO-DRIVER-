import 'package:flutter/material.dart';
import 'package:beepgo_driver/gui/design/bg_design.dart';

class DriverTodaySummary extends StatelessWidget {
  final int todayTripsCount;
  final double todayCash;
  final double? totalRevenue;
  final double? ratingAverage;
  final VoidCallback? onRatingTap;
  final String currency;
  // inside the navy home header: translucent tiles, white text, gold icons
  final bool onDark;

  const DriverTodaySummary({
    super.key,
    required this.todayTripsCount,
    required this.todayCash,
    required this.totalRevenue,
    this.ratingAverage,
    this.onRatingTap,
    this.currency = "ج.م",
    this.onDark = false,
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
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final unit = !ar && currency == "ج.م" ? 'EGP' : currency;
    final revenue = totalRevenue ?? 0.0;
    final tripsCountDisplay = todayTripsCount.toString();
    final cashDisplay = _formatAmount(todayCash);
    final revenueDisplay = _formatAmount(revenue);
    final ratingDisplay = ratingAverage != null
        ? ratingAverage!.toStringAsFixed(1)
        : "—";

    final cards = [
      _SummaryCardData(
        icon: Icons.directions_bus_outlined,
        iconColor: BgColors.navy,
        iconBgColor: BgColors.infoSoft,
        value: tripsCountDisplay,
        label: ar ? "رحلات اليوم" : "Trips today",
      ),
      _SummaryCardData(
        icon: Icons.payments_outlined,
        iconColor: BgColors.success,
        iconBgColor: BgColors.successSoft,
        value: "$cashDisplay $unit",
        label: ar ? "كاش اليوم" : "Cash today",
        valueColor: BgColors.success,
      ),
      _SummaryCardData(
        icon: Icons.account_balance_wallet_outlined,
        iconColor: const Color(0xFFD97706),
        iconBgColor: BgColors.orangeSoft,
        value: "$revenueDisplay $unit",
        label: ar ? "الإيرادات" : "Revenue",
      ),
      _SummaryCardData(
        icon: Icons.star_rounded,
        iconColor: BgColors.orange,
        iconBgColor: BgColors.orangeSoft,
        value: ratingDisplay,
        label: ar ? "تقييمي" : "My rating",
        onTap: onRatingTap,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            ar ? "ملخص اليوم" : "Daily summary",
            style: onDark
                ? BgText.section16Bold.copyWith(color: Colors.white, fontSize: 15)
                : BgText.section16Bold,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final minWidth = MediaQuery.textScalerOf(context).scale(138);
            final columns = width >= 4 * minWidth + 24
                ? 4
                : width >= 2 * minWidth + 8
                ? 2
                : 1;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final data in cards)
                  SizedBox(
                    width: (width - 8 * (columns - 1)) / columns,
                    child: _buildSummaryCard(data),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildSummaryCard(_SummaryCardData data) {
    if (onDark) return _buildDarkSummaryCard(data);
    final card = Container(
      constraints: const BoxConstraints(minHeight: 72),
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
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  data.label,

                  style: const TextStyle(
                    color: BgColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFamily: BgText.fontFamily,
                    height: 1.45,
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

extension on DriverTodaySummary {
  Widget _buildDarkSummaryCard(_SummaryCardData data) {
    final card = Container(
      constraints: const BoxConstraints(minHeight: 68),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(data.icon, color: BgColors.orange, size: 19),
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
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      fontFamily: BgText.fontFamily,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  data.label,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFamily: BgText.fontFamily,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          if (data.onTap != null)
            Icon(Icons.chevron_left_rounded, color: Colors.white.withValues(alpha: 0.6), size: 18),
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
