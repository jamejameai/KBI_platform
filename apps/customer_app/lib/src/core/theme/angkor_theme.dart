import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// ANGKOR Official Master Design Tokens & Theme System
/// Inspired by Apple design principles: Simplicity, Clarity, Meaningful Whitespace, Strong Typography.
class AngkorTheme {
  // 1. Official Color System (Exact HEX)
  static const Color white = Color(0xFFFFFFFF);
  static const Color dark = Color(0xFF171A18);
  static const Color gray = Color(0xFF858C87);
  static const Color lightGray = Color(0xFFF3F5F3);
  static const Color lightGreen = Color(0xFFA9D2B4);
  static const Color green = lightGreen;
  static const Color paleGreen = Color(0xFFDCEBDD);
  static const Color border = Color(0xFFE5E9E5);
  static const Color mutedText = Color(0xFF858C87);

  // Semantic Status Colors (Subtle, Restrained)
  static const Color success = Color(0xFF2E7D32);
  static const Color error = Color(0xFFC62828);
  static const Color warning = Color(0xFFEF6C00);

  // 2. 4px Spacing System
  static const double space4 = 4.0;
  static const double space8 = 8.0;
  static const double space12 = 12.0;
  static const double space16 = 16.0;
  static const double space20 = 20.0;
  static const double space24 = 24.0;
  static const double space32 = 32.0;
  static const double space40 = 40.0;

  // 3. Corner Radii
  static const double radiusSmall = 8.0;
  static const double radiusMedium = 12.0;
  static const double radiusLarge = 16.0;

  // 4. Material 3 Light Theme Implementation
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: white,
      colorScheme: const ColorScheme(
        brightness: Brightness.light,
        primary: dark,
        onPrimary: white,
        secondary: lightGray,
        onSecondary: dark,
        surface: white,
        onSurface: dark,
        error: error,
        onError: white,
        outline: border,
        surfaceContainerHighest: lightGray,
      ),
      dividerColor: border,
      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),
      // Clean, non-distracting typography
      textTheme: TextTheme(
        displayLarge: GoogleFonts.kantumruyPro(
          fontSize: 32,
          fontWeight: FontWeight.w600,
          color: dark,
          height: 1.35,
          letterSpacing: -0.5,
        ),
        headlineLarge: GoogleFonts.kantumruyPro(
          fontSize: 26,
          fontWeight: FontWeight.w600,
          color: dark,
          height: 1.4,
          letterSpacing: -0.3,
        ),
        headlineMedium: GoogleFonts.kantumruyPro(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: dark,
          height: 1.4,
        ),
        titleLarge: GoogleFonts.kantumruyPro(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: dark,
          height: 1.45,
        ),
        titleMedium: GoogleFonts.kantumruyPro(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: dark,
          height: 1.45,
        ),
        bodyLarge: GoogleFonts.kantumruyPro(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          color: dark,
          height: 1.5,
        ),
        bodyMedium: GoogleFonts.kantumruyPro(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: gray,
          height: 1.5,
        ),
        bodySmall: GoogleFonts.kantumruyPro(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: gray,
          height: 1.4,
        ),
        labelLarge: GoogleFonts.kantumruyPro(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: white,
          height: 1.4,
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: white,
        foregroundColor: dark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: dark,
          height: 1.3,
        ),
      ),
      // Primary Buttons: Solid Dark #171A18, Text White #FFFFFF, flat
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: dark,
          foregroundColor: white,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMedium),
          ),
          textStyle: GoogleFonts.kantumruyPro(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: white,
          ),
        ),
      ),
      // Secondary Buttons: Light Gray #F3F5F3, Text Dark #171A18
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: lightGray,
          foregroundColor: dark,
          side: const BorderSide(color: border, width: 1),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMedium),
          ),
          textStyle: GoogleFonts.kantumruyPro(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: dark,
          ),
        ),
      ),
      // Flat, subtle cards with clean borders, zero heavy elevation
      cardTheme: CardThemeData(
        color: white,
        elevation: 0,
        shadowColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          side: const BorderSide(color: border, width: 1),
        ),
      ),
      // Clean inputs
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightGray,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        hintStyle: GoogleFonts.kantumruyPro(color: gray, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: const BorderSide(color: dark, width: 1.2),
        ),
      ),
      // Bottom Navigation: White background, subtle top border, dark icons
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: white,
        elevation: 0,
        selectedItemColor: dark,
        unselectedItemColor: gray,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
        unselectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w400),
      ),
    );
  }

  /// Central Khmer / English Typography System
  static TextTheme khmerTextTheme() => lightTheme.textTheme;
}

