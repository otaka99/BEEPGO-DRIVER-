import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

//App colors and theme
class AppTheme {

  AppTheme._();

  static const Color veryLightPrimary = Color.fromARGB(255, 145, 178, 250);
  static const Color lightPrimary = Color(0x7F2C1FBC);
  static const Color primary = Color(0xFF2C1FBC);
  static const Color darkPrimary = Color(0xFF1A0F91);

  // BeepGo Colors
  static const Color beepgoDarkNavy = Color(0xFF0B1E43);
  static const Color beepgoVeryDarkNavy = Color(0xFF060B1E);
  static const Color beepgoAccentYellow = Color(0xFFFF9F1C);
  static const Color beepgoBackground = Color(0xFFF8F9FA);

  static const Color darkColorSecondary = Color(0xFFf00000);
  static const Color colorSecondary = Color(0xFFFE7C71);

  static const Color backgroundColor = Colors.white;

  static const Color veryLightGrey = Color(0xFFf7f7f7);
  static const Color lightGrey = Color(0xFFe6e6e6);
  static const Color normalGrey= Color(0xFF8E8E8E);
  static const Color darkGrey = Color(0xFF263238);

  static const String fontName = "Cairo";

  static TextStyle captionGray =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.normal,
        fontSize: 12,
        letterSpacing: 0.2,
        color: normalGrey, // was colorAccent
      ));

  static TextStyle headlineBig = const TextStyle(
    color: primary,
    fontSize: 35,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w700,
  );
  static TextStyle textGreySmall = const TextStyle(
    color: AppTheme.normalGrey,
    fontSize: 14,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w400,
  );
  static TextStyle textGraySmallBold = const TextStyle(
    color: AppTheme.normalGrey,
    fontSize: 14,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w700,
  );

  static TextStyle textPrimarySmallBold = const TextStyle(
    color: AppTheme.primary,
    fontSize: 14,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w700,
  );

  static TextStyle textGreyMedium = const TextStyle(
    color: AppTheme.normalGrey,
    fontSize: 16,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w700,
  );
  static TextStyle textGreyLarge = const TextStyle(
    color: AppTheme.normalGrey,
    fontSize: 20,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w700,
  );
  static TextStyle textDarkBlueSmall = const TextStyle(
    color: AppTheme.primary,
    fontSize: 14,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w700,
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
  static TextStyle textDarkBlueXL = const TextStyle(
    color: AppTheme.primary,
    fontSize: 24,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w700,
  );
  static TextStyle textDarkerBlueLarge = const TextStyle(
    color: AppTheme.primary,
    fontSize: 20,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w700,
  );
  static TextStyle textDarkerBlueXL = const TextStyle(
    color: AppTheme.primary,
    fontSize: 38,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w700,
  );
  static TextStyle textDarkestBlueMedium = const TextStyle(
    color: AppTheme.lightPrimary,
    fontSize: 16,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w700,
  );
  static TextStyle textWhiteMedium = const TextStyle(
    color: Colors.white,
    fontSize: 16,
    fontFamily: 'Cairo',
    fontWeight: FontWeight.w700,
  );
  static TextStyle bold24Grey90 =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 24,
        color: AppTheme.darkGrey,
      ));


  static TextStyle menu =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontSize: 18,
        color: AppTheme.darkPrimary,
      ));

  static TextStyle bold20Black =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 20,
        color: Colors.black,
      ));

  static TextStyle bold14Grey60 =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 14,
        letterSpacing: 0.27,
        color: AppTheme.normalGrey,
      ));

  static TextStyle bold16Black =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 16,
        letterSpacing: 0.27,
        color: Colors.black,
      ));


  static TextStyle bold14Black =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 14,
        letterSpacing: 0.27,
        color: Colors.black,
      ));

  static TextStyle bold14DarkBlue =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 14,
        letterSpacing: 0.27,
        color: AppTheme.primary,
      ));

  static TextStyle title =
  GoogleFonts.getFont('Cairo',
    textStyle:const TextStyle(
      color: AppTheme.primary,
      fontSize: 20,
      fontFamily: 'Cairo',
      fontWeight: FontWeight.w700,
    ),);

  static TextStyle bold20DarkBlue =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 20,
        color: AppTheme.primary,
        height: 1.5,
      ));

  static TextStyle bold16DarkBlue =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 16,
        color: AppTheme.primary,
        height: 1.5,
      ));

  static TextStyle bold20Primary =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 20,
        letterSpacing: 0.18,
        color: AppTheme.primary,
      ));

  static TextStyle bold18Green =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontFamily: fontName,
        fontWeight: FontWeight.bold,
        fontSize: 18,
        letterSpacing: 0.18,
        color: Colors.green,
      ));


  static TextStyle bold14Secondary =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 14,
        letterSpacing: 0.18,
        color: colorSecondary,
      ));

  static TextStyle bold16Secondary =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 16,
        letterSpacing: 0.18,
        color: colorSecondary,
      ));

  static TextStyle coloredGreenSubTitle =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontSize: 14,
        letterSpacing: 0.18,
        color: Colors.green,
      ));

  static const TextStyle coloredRedTitle = TextStyle( // h6 -> title
    fontFamily: fontName,
    fontWeight: FontWeight.bold,
    fontSize: 18,
    letterSpacing: 0.18,
    color: AppTheme.colorSecondary,
  );

  static const TextStyle coloredRedTitle2 = TextStyle( // h6 -> title
    fontFamily: fontName,
    fontWeight: FontWeight.w500,
    fontSize: 16,
    color: AppTheme.colorSecondary,
  );

  static TextStyle subtitle =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 13,
        color: Colors.black,
      ));

  static const TextStyle coloredSubtitle = TextStyle( // subtitle2 -> subtitle
    fontFamily: fontName,
    fontWeight: FontWeight.normal,
    fontSize: 13,
    color: Colors.black,
  );


  static const TextStyle redColoredSubtitle = TextStyle( // subtitle2 -> subtitle
    fontFamily: fontName,
    fontWeight: FontWeight.normal,
    fontSize: 13,
    color: AppTheme.colorSecondary,
  );


  static const TextStyle paragraph = TextStyle( // body1 -> body2
    fontFamily: fontName,
    fontWeight: FontWeight.w400,
    fontSize: 14,
    letterSpacing: 0.2,
    color: Colors.black,
  );

  static TextStyle caption =
  GoogleFonts.getFont('Cairo',
      textStyle:const TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 18,
        letterSpacing: 0.2,
        color: darkGrey, // was colorAccent
      ));


  static const TextStyle subCaption2 = TextStyle( // Caption -> caption
    fontFamily: fontName,
    fontWeight: FontWeight.w500,
    fontSize: 14,
    color: darkGrey, // was colorAccent
  );

// Form Error
  static final RegExp emailValidatorRegExp =
  RegExp(r"^[a-zA-Z0-9.]+@[a-zA-Z0-9]+\.[a-zA-Z]+");
  static final RegExp phoneNumberValidatorRegExp = RegExp(r"^(?:[+0]9)?[0-9]{10}$");
  static const String kEmailNullError = "يرجى إدخال البريد الإلكتروني.";
  static const String kInvalidEmailError = "صيغة البريد الإلكتروني غير صحيحة.";
  static const String kPassNullError = "يرجى إدخال كلمة المرور.";
  static const String kConfirmPassNullError = "تأكيد كلمة المرور مطلوب";
  static const String kShortPassError = "كلمة المرور قصيرة جداً";
  static const String kMatchPassError = "كلمة المرور غير متطابقة";
  static const String kNameNullError = "الاسم مطلوب";
  static const String kPhoneNumberNullError = "رقم الهاتف مطلوب";
  static const String kInvalidPhoneNumberError = "رقم الهاتف غير صحيح";
  static const String kAddressNullError = "العنوان مطلوب";
  static const String kIterestsNullError = "Please enter your interests";

  static const String kNumberNullError = "Please enter a number";
  static const String kInvalidNumberError = "Please enter a valid number";


}


