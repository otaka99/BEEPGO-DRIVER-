import 'package:flutter/material.dart';
import 'bg_tokens.dart';

/// Standard flat white card with 1px border, radius 16, and padding 14.
class BgCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  const BgCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding ?? const EdgeInsets.all(BgSpacing.cardPad),
      decoration: BoxDecoration(
        color: BgColors.card,
        borderRadius: BorderRadius.circular(BgRadius.card),
        border: Border.all(color: BgColors.border, width: 1),
      ),
      child: child,
    );
  }
}

enum BgBannerVariant { info, success, error }

/// Tinted info/success/error banner with icon and message.
class BgInfoBanner extends StatelessWidget {
  final String message;
  final BgBannerVariant variant;
  final IconData? icon;

  const BgInfoBanner({
    super.key,
    required this.message,
    this.variant = BgBannerVariant.info,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final Color bgColor;
    final Color borderColor;
    final Color fgColor;
    final IconData defaultIcon;

    switch (variant) {
      case BgBannerVariant.info:
        bgColor = BgColors.infoSoft;
        borderColor = BgColors.infoBorder;
        fgColor = BgColors.infoText;
        defaultIcon = Icons.info_outline_rounded;
        break;
      case BgBannerVariant.success:
        bgColor = BgColors.successSoft;
        borderColor = BgColors.successBorder;
        fgColor = BgColors.success;
        defaultIcon = Icons.check_circle_outline_rounded;
        break;
      case BgBannerVariant.error:
        bgColor = BgColors.dangerSoft;
        borderColor = BgColors.dangerBorder;
        fgColor = BgColors.danger;
        defaultIcon = Icons.error_outline_rounded;
        break;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(BgRadius.input),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon ?? defaultIcon, size: 18, color: fgColor),
          const SizedBox(width: BgSpacing.iconGap),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                fontFamily: BgText.fontFamily,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: fgColor,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
