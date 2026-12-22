import 'package:flutter/material.dart';
import 'bg_tokens.dart';

class _BgButtonBase extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final Color backgroundColor;
  final Color foregroundColor;
  final BorderSide? side;
  final bool greyWhenDisabled;

  const _BgButtonBase({
    required this.label,
    required this.onPressed,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
    this.isLoading = false,
    this.side,
    this.greyWhenDisabled = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null && !isLoading;
    final bool isGrey = greyWhenDisabled && onPressed == null && !isLoading;
    final Color contentColor = isGrey ? BgColors.muted : foregroundColor;
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: BgHeights.button),
      child: ElevatedButton(
        onPressed: enabled ? onPressed : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
          disabledBackgroundColor: isGrey ? BgColors.border : backgroundColor.withValues(alpha: 0.55),
          disabledForegroundColor: foregroundColor.withValues(alpha: 0.7),
          elevation: 0,
          shadowColor: Colors.transparent,
          side: side,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BgRadius.button),
          ),
        ),
        child: isLoading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  valueColor: AlwaysStoppedAnimation<Color>(foregroundColor),
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: contentColor),
                    const SizedBox(width: BgSpacing.iconGap),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: BgText.fontFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: contentColor,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Primary navy button (minimum height 52, radius 14).
class BgPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;

  const BgPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return _BgButtonBase(
      label: label,
      onPressed: onPressed,
      icon: icon,
      isLoading: isLoading,
      backgroundColor: BgColors.navy,
      foregroundColor: Colors.white,
    );
  }
}

/// Secondary outlined button (minimum height 52, radius 14).
class BgSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;

  const BgSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return _BgButtonBase(
      label: label,
      onPressed: onPressed,
      icon: icon,
      isLoading: isLoading,
      backgroundColor: BgColors.card,
      foregroundColor: BgColors.navy,
      side: const BorderSide(color: BgColors.border, width: 1.5),
    );
  }
}

/// Gold button with white text, grey while disabled (minimum height 52, radius 14).
class BgAccentButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;

  const BgAccentButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return _BgButtonBase(
      label: label,
      onPressed: onPressed,
      icon: icon,
      isLoading: isLoading,
      backgroundColor: BgColors.orange,
      // white text on gold, like the customer app
      foregroundColor: Colors.white,
      greyWhenDisabled: true,
    );
  }
}
