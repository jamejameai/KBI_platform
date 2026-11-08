import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class DriverAppTheme {
  // High-contrast, large-format theme for outdoor motorcycle delivery
  static const Color primaryTeal = Color(0xFF0F766E);
  static const Color primaryLight = Color(0xFFCCFBF1);
  static const Color onlineGreen = Color(0xFF047857);
  static const Color charcoal = Color(0xFF111827);
  static const Color secondarySlate = Color(0xFF4B5563);
  static const Color backgroundLight = Color(0xFFF3F4F6);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color borderGray = Color(0xFFE5E7EB);
  static const Color amberWarning = Color(0xFFD97706);

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryTeal,
        primary: primaryTeal,
        onPrimary: surfaceWhite,
        surface: surfaceWhite,
        onSurface: charcoal,
      ),
      scaffoldBackgroundColor: backgroundLight,
      textTheme: TextTheme(
        displayLarge: GoogleFonts.battambang(fontSize: 30, fontWeight: FontWeight.bold, color: charcoal, height: 1.5),
        headlineMedium: GoogleFonts.battambang(fontSize: 22, fontWeight: FontWeight.bold, color: charcoal, height: 1.5),
        titleLarge: GoogleFonts.battambang(fontSize: 19, fontWeight: FontWeight.bold, color: charcoal, height: 1.5),
        titleMedium: GoogleFonts.kantumruyPro(fontSize: 17, fontWeight: FontWeight.bold, color: charcoal, height: 1.5),
        bodyLarge: GoogleFonts.kantumruyPro(fontSize: 16, fontWeight: FontWeight.w600, color: charcoal, height: 1.5),
        bodyMedium: GoogleFonts.kantumruyPro(fontSize: 15, fontWeight: FontWeight.normal, color: secondarySlate, height: 1.5),
        labelLarge: GoogleFonts.kantumruyPro(fontSize: 16, fontWeight: FontWeight.bold, color: surfaceWhite, height: 1.5),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surfaceWhite,
        foregroundColor: charcoal,
        elevation: 0,
        titleTextStyle: GoogleFonts.battambang(fontSize: 19, fontWeight: FontWeight.bold, color: charcoal, height: 1.5),
      ),
      cardTheme: CardThemeData(
        color: surfaceWhite,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: borderGray, width: 1.2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryTeal,
          foregroundColor: surfaceWhite,
          elevation: 2,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: GoogleFonts.kantumruyPro(fontSize: 16, fontWeight: FontWeight.bold, height: 1.5),
        ),
      ),
    );
  }
}
