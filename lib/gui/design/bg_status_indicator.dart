import 'package:flutter/material.dart';
import 'bg_tokens.dart';

class BgStatusIndicator extends StatelessWidget {
  final bool isActive;
  final VoidCallback? onTap;
  // on the navy header: translucent white pill with white text
  final bool onDark;

  const BgStatusIndicator({
    super.key,
    required this.isActive,
    this.onTap,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final child = Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: onDark ? Colors.white.withValues(alpha: 0.12) : BgColors.card,
        borderRadius: BorderRadius.circular(onDark ? 15 : 10),
        border: Border.all(
          color: onDark ? Colors.white.withValues(alpha: 0.18) : BgColors.border,
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive
                  ? (onDark ? const Color(0xFF22C55E) : BgColors.success)
                  : BgColors.muted2,
              boxShadow: isActive
                  ? [
                      BoxShadow(
                        color: BgColors.success.withValues(alpha: 0.35),
                        blurRadius: 4,
                        spreadRadius: 1.5,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            isActive ? 'نشط' : 'غير نشط',
            style: TextStyle(
              color: onDark ? Colors.white : BgColors.navy,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFamily: BgText.fontFamily,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return child;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(onDark ? 15 : 10),
        child: child,
      ),
    );
  }
}
