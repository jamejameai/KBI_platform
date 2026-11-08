import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Khmer-First Brand Color Tokens
  static const Color primaryTeal = Color(0xFF0F766E); // Deep Palm Teal
  static const Color primaryLight = Color(0xFFE6FFFA);
  static const Color charcoal = Color(0xFF111827);
  static const Color secondarySlate = Color(0xFF4B5563);
  static const Color backgroundLight = Color(0xFFF9FAFB);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color borderGray = Color(0xFFE5E7EB);
  static const Color successGreen = Color(0xFF047857);
  static const Color warningAmber = Color(0xFFD97706);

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
        displayLarge: GoogleFonts.battambang(fontSize: 28, fontWeight: FontWeight.bold, color: charcoal, height: 1.5),
        headlineMedium: GoogleFonts.battambang(fontSize: 20, fontWeight: FontWeight.bold, color: charcoal, height: 1.5),
        titleLarge: GoogleFonts.battambang(fontSize: 18, fontWeight: FontWeight.bold, color: charcoal, height: 1.5),
        titleMedium: GoogleFonts.kantumruyPro(fontSize: 16, fontWeight: FontWeight.w600, color: charcoal, height: 1.5),
        bodyLarge: GoogleFonts.kantumruyPro(fontSize: 15, fontWeight: FontWeight.normal, color: charcoal, height: 1.5),
        bodyMedium: GoogleFonts.kantumruyPro(fontSize: 14, fontWeight: FontWeight.normal, color: secondarySlate, height: 1.5),
        labelLarge: GoogleFonts.kantumruyPro(fontSize: 14, fontWeight: FontWeight.bold, color: surfaceWhite, height: 1.5),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: surfaceWhite,
        foregroundColor: charcoal,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.battambang(fontSize: 18, fontWeight: FontWeight.bold, color: charcoal, height: 1.5),
      ),
      cardTheme: CardThemeData(
        color: surfaceWhite,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: borderGray, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryTeal,
          foregroundColor: surfaceWhite,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: GoogleFonts.kantumruyPro(fontSize: 15, fontWeight: FontWeight.bold, height: 1.5),
        ),
      ),
    );
  }
}
