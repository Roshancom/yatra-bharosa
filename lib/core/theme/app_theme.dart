import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Typography and Material 3 theme definitions for Yatra Bharosa.
abstract final class AppTheme {
  static const double screenHorizontalPadding = 22;
  static const double screenTopPadding = 28;
  static const double screenBottomPadding = 16;
  static const double blockGap = 14;

  static const double cardRadius = 16;
  static const double buttonRadius = 14;
  static const double inputRadius = 12;
  static const double chipRadius = 12;

  static const double buttonMinHeight = 52;
  static const double inputHeight = 48;
  static const double minTapTarget = 44;

  static TextStyle get welcomeTitle => GoogleFonts.inter(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        color: AppColors.navy,
        height: 1.18,
      );

  static TextStyle get h1 => GoogleFonts.inter(
        fontSize: 25,
        fontWeight: FontWeight.w700,
        color: AppColors.navy,
        height: 1.24,
      );

  static TextStyle get bigNumber => GoogleFonts.inter(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: AppColors.navy,
        height: 1.2,
      );

  static TextStyle get body => GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: AppColors.mutedText,
        height: 1.5,
      );

  static TextStyle get bodyPrimary => GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: AppColors.text,
        height: 1.5,
      );

  static TextStyle get labelUppercase => GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.04 * 12,
        color: AppColors.mutedText,
      );

  static TextStyle get fieldLabel => GoogleFonts.inter(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: AppColors.navy,
      );

  static TextStyle get navLabel => GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w600,
      );

  static ThemeData buildTheme({required bool isAbhibhavak}) {
    final scaffoldBg = isAbhibhavak ? AppColors.abhibhavakBg : AppColors.white;
    final primary = isAbhibhavak ? AppColors.navy : AppColors.teal;

    final baseTextTheme = GoogleFonts.interTextTheme();

    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: scaffoldBg,
      colorScheme: ColorScheme.light(
        primary: primary,
        onPrimary: AppColors.white,
        secondary: AppColors.navy,
        onSecondary: AppColors.white,
        surface: scaffoldBg,
        onSurface: AppColors.text,
        error: AppColors.red,
        onError: AppColors.white,
        outline: AppColors.border,
      ),
      textTheme: baseTextTheme.copyWith(
        headlineMedium: h1,
        bodyMedium: body,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        hintStyle: GoogleFonts.inter(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          color: AppColors.mutedText,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: const BorderSide(color: AppColors.inputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: const BorderSide(color: AppColors.inputBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: const BorderSide(color: AppColors.navy, width: 1.5),
        ),
      ),
      dividerColor: AppColors.border,
    );
  }
}
