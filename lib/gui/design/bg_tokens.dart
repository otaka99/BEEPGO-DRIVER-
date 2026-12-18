import 'package:flutter/material.dart';

/// BeepGo Driver design tokens (colors, spacing, radii, heights, typography).
class BgColors {
  BgColors._();

  // same navy and gold as the customer app
  static const Color navy = Color(0xFF082C69);
  static const Color navyDark = Color(0xFF061B40);
  static const Color orange = Color(0xFFF5A114);
  static const Color muted = Color(0xFF64748B);
  static const Color muted2 = Color(0xFF94A3B8);
  static const Color border = Color(0xFFE2E8F0);
  static const Color bg = Color(0xFFF7F8FC);
  static const Color card = Color(0xFFFFFFFF);
  static const Color success = Color(0xFF16A34A);
  static const Color successSoft = Color(0xFFE8F8F0);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerSoft = Color(0xFFFEF2F2);
  static const Color orangeSoft = Color(0xFFFFF4E5);
  static const Color infoSoft = Color(0xFFEFF6FF);
  static const Color infoBorder = Color(0xFFDBEAFE);
  static const Color infoText = Color(0xFF1E3A8A);
  static const Color successBorder = Color(0xFFBBF7D0);
  static const Color dangerBorder = Color(0xFFFECACA);
}

class BgSpacing {
  BgSpacing._();

  static const double screenH = 16.0;
  static const double cardPad = 14.0;
  static const double iconGap = 8.0;
}

class BgRadius {
  BgRadius._();

  static const double card = 16.0;
  static const double button = 14.0;
  static const double input = 12.0;
}

class BgHeights {
  BgHeights._();

  static const double button = 52.0;
  static const double input = 52.0;
}

class BgText {
  BgText._();

  static const String fontFamily = 'Cairo';

  static const TextStyle title18Bold = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: BgColors.navy,
  );

  static const TextStyle section16Bold = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: BgColors.navy,
  );

  static const TextStyle body14 = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: BgColors.navy,
  );

  static const TextStyle caption12Muted = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: BgColors.muted,
  );
}
