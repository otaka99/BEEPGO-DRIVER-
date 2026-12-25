import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

//App colors and theme
class AppTheme {

  AppTheme._();

  // Same palette as the customer app: navy primary, gold accent (white text on gold),
  // slate greys, Cairo everywhere.
  static const Color veryLightPrimary = Color(0xFF94A3B8);
  static const Color lightPrimary = Color(0xFF1E3A8A);
  static const Color primary = Color(0xFF082C69);
  static const Color darkPrimary = Color(0xFF061B40);

  // BeepGo Colors
  static const Color beepgoDarkNavy = Color(0xFF082C69);
  static const Color beepgoAccentYellow = Color(0xFFF5A114);
  static const Color beepgoBackground = Color(0xFFF7F8FC);

  static const Color colorSecondary = Color(0xFFF5A114);

  static const Color backgroundColor = Colors.white;

  static const Color veryLightGrey = Color(0xFFF1F5F9);
  static const Color lightGrey = Color(0xFFE2E8F0);
  static const Color normalGrey = Color(0xFF5B6B82);
  static const Color darkGrey = Color(0xFF081A38);

  // brand semantic colours (same values as the customer app)
  static const Color gold = Color(0xFFF5A114);
  static const Color navy = Color(0xFF082C69);
  static const Color darkNavy = Color(0xFF061B40);
  static const Color success = Color(0xFF16A36D);
  static const Color error = Color(0xFFDC4C64);

  static TextStyle textGreySmall = const TextStyle(
    color: AppTheme.normalGrey,
    fontSize: 14,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w400,
  );

  static TextStyle textDarkBlueMedium = const TextStyle(
    color: AppTheme.primary,
    fontSize: 16,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w700,
  );
  static TextStyle textDarkBlueLarge = const TextStyle(
    color: AppTheme.primary,
    fontSize: 20,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w700,
  );
  static TextStyle textWhiteMedium = const TextStyle(
    color: Colors.white,
    fontSize: 16,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w700,
  );



  static TextStyle title =
  GoogleFonts.getFont('Cairo',
    textStyle:const TextStyle(
      color: AppTheme.primary,
      fontSize: 20,
      fontFamily: 'Cairo',
      fontWeight: FontWeight.w700,
    ),);

  static TextStyle bold16DarkBlue =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 16,
        color: AppTheme.primary,
        height: 1.5,
      ));


  static TextStyle subtitle =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 13,
        color: Colors.black,
      ));



  static TextStyle caption =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 18,
        letterSpacing: 0.2,
        color: darkGrey, // was colorAccent
      ));


// Form Error
  static final RegExp emailValidatorRegExp = RegExp(
      r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?\.)+[a-zA-Z]{2,}$");

  // phone keyboards add a space after a suggested email, and Arabic keyboards can add
  // invisible direction marks; Firebase refuses both
  static final RegExp _invisibleMarks =
      RegExp(r"[\u200B-\u200F\u202A-\u202E\u2060-\u2069\uFEFF]");
  static String cleanEmail(String? value) =>
      (value ?? '').replaceAll(_invisibleMarks, '').trim();
  static bool isValidEmail(String? value) =>
      emailValidatorRegExp.hasMatch(cleanEmail(value));

  static const String kEmailNullError = "يرجى إدخال البريد الإلكتروني.";
  static const String kInvalidEmailError = "صيغة البريد الإلكتروني غير صحيحة.";
  static const String kPassNullError = "يرجى إدخال كلمة المرور.";
  static const String kConfirmPassNullError = "تأكيد كلمة المرور مطلوب";
  static const String kShortPassError = "كلمة المرور قصيرة جداً";
  static const String kMatchPassError = "كلمة المرور غير متطابقة";
  static const String kNameNullError = "الاسم مطلوب";


}


