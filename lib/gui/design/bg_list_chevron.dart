import 'package:flutter/material.dart';
import 'bg_tokens.dart';

/// Standardized list row chevron that always points left in RTL ("enter page").
class BgListChevron extends StatelessWidget {
  final Color color;
  final double size;

  const BgListChevron({
    super.key,
    this.color = BgColors.muted2,
    this.size = 18,
  });

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.chevron_left_rounded,
      textDirection: TextDirection.ltr,
      size: size,
      color: color,
    );
  }
}
