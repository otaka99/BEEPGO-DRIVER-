import 'package:flutter/material.dart';
import 'bg_tokens.dart';

class BgStatusIndicator extends StatelessWidget {
  final bool isActive;
  final VoidCallback? onTap;

  const BgStatusIndicator({
    super.key,
    required this.isActive,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final child = Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: BgColors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: BgColors.border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive ? BgColors.success : BgColors.muted2,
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
            style: const TextStyle(
              color: BgColors.navy,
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
        borderRadius: BorderRadius.circular(10),
        child: child,
      ),
    );
  }
}
