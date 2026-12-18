import 'package:flutter/material.dart';
import 'bg_tokens.dart';

class BgIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final bool showBadge;
  // on the navy header: translucent white circle with a white icon
  final bool onDark;

  const BgIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.showBadge = false,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(onDark ? 20 : 12);
    return Material(
      color: onDark ? Colors.white.withValues(alpha: 0.12) : BgColors.card,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: onDark ? Colors.white.withValues(alpha: 0.18) : BgColors.border,
              width: 1,
            ),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Center(
                child: Icon(
                  icon,
                  size: 20,
                  color: onDark ? Colors.white : BgColors.navy,
                ),
              ),
              if (showBadge)
                PositionedDirectional(
                  top: onDark ? 8 : 6,
                  start: onDark ? 9 : 6,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: BgColors.orange,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: onDark ? BgColors.navy : Colors.white,
                        width: 2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
