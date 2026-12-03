import 'package:flutter/material.dart';
import 'bg_tokens.dart';

/// Standardized 36x36 back button that always points right in RTL and sits at start.
class BgBackButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const BgBackButton({super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: BgColors.bg,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onPressed ?? () => Navigator.maybePop(context),
        child: const SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: Icon(
              Icons.arrow_forward_rounded,
              textDirection: TextDirection.ltr,
              size: 20,
              color: BgColors.navy,
            ),
          ),
        ),
      ),
    );
  }
}
