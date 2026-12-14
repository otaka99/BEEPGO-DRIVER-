import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

//App colors and theme
class AppTheme {

  AppTheme._();

  static const Color veryLightPrimary = Color.fromARGB(255, 145, 178, 250);
  static const Color primary = Color(0xFF2C1FBC);
  static const Color darkPrimary = Color(0xFF1A0F91);

  // BeepGo Colors
  static const Color beepgoDarkNavy = Color(0xFF0B1E43);
  static const Color beepgoAccentYellow = Color(0xFFFF9F1C);
  static const Color beepgoBackground = Color(0xFFF8F9FA);

  static const Color colorSecondary = Color(0xFFFE7C71);

  static const Color backgroundColor = Colors.white;

  static const Color veryLightGrey = Color(0xFFf7f7f7);
  static const Color lightGrey = Color(0xFFe6e6e6);
  static const Color normalGrey= Color(0xFF8E8E8E);
  static const Color darkGrey = Color(0xFF263238);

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


  static TextStyle menu =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontSize: 18,
        color: AppTheme.darkPrimary,
      ));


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
  static final RegExp emailValidatorRegExp =
  RegExp(r"^[a-zA-Z0-9.]+@[a-zA-Z0-9]+\.[a-zA-Z]+");
  static const String kEmailNullError = "يرجى إدخال البريد الإلكتروني.";
  static const String kInvalidEmailError = "صيغة البريد الإلكتروني غير صحيحة.";
  static const String kPassNullError = "يرجى إدخال كلمة المرور.";
  static const String kConfirmPassNullError = "تأكيد كلمة المرور مطلوب";
  static const String kShortPassError = "كلمة المرور قصيرة جداً";
  static const String kMatchPassError = "كلمة المرور غير متطابقة";
  static const String kNameNullError = "الاسم مطلوب";


}


