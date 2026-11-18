import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// KBI design tokens — minimal, Apple-style.
///
/// Rules (keep the app calm and "not AI-looking"):
///  * Neutral first: grouped light-gray background, white surfaces, black text.
///  * One meaning per colour: [success] = money in / profit, [error] = loss /
///    destructive, [warning] = low-stock dot only. Nothing else is coloured.
///  * No tinted cards, no gradients, no coloured icon bubbles, no shadows on
///    cards. Hierarchy comes from type size, weight and spacing.
class AngkorTheme {
  // Neutrals
  static const Color white = Color(0xFFFFFFFF);
  static const Color dark = Color(0xFF171A18); // primary label, buttons
  /// Secondary text (≥ 4.5:1 on white and on [lightGray]).
  static const Color textSecondary = Color(0xFF5F6661);
  /// Tertiary: placeholders, disabled, decorative icons (non-text ≥ 3:1).
  static const Color gray = Color(0xFF858C87);
  static const Color lightGray = Color(0xFFF3F5F3); // grouped background
  static const Color border = Color(0xFFE5E9E5); // hairline separators

  // Meaning colours (used sparingly)
  static const Color success = Color(0xFF2E7D32);
  static const Color error = Color(0xFFC62828);
  static const Color warning = Color(0xFFEF6C00);

  // Brand (logo / splash only — kept for compatibility)
  static const Color lightGreen = Color(0xFFA9D2B4);
  static const Color green = lightGreen;
  static const Color paleGreen = Color(0xFFDCEBDD);
  static const Color mutedText = gray;

  // Fonts: system font (SF Pro on iPhone) for Latin, Kantumruy Pro for Khmer.
  static const String fontEnglish = 'PlusJakartaSans'; // logo wordmark only
  static const String fontKhmer = 'KantumruyPro';
  static const List<String> fontFallbackKm = ['.AppleSystemUIFont'];
  static const List<String> fontFallbackEn = [fontKhmer];

  // Spacing (8pt grid)
  static const double space4 = 4.0;
  static const double space8 = 8.0;
  static const double space12 = 12.0;
  static const double space16 = 16.0;
  static const double space20 = 20.0;
  static const double space24 = 24.0;
  static const double space32 = 32.0;
  static const double space40 = 40.0;

  // Radii (iOS inset-grouped ≈ 12)
  static const double radiusSmall = 8.0;
  static const double radiusMedium = 12.0;
  static const double radiusLarge = 14.0;

  /// null = platform system font (SF Pro on iOS, Roboto on Android).
  static String? primaryFontFamily({required bool isKm}) =>
      isKm ? fontKhmer : null;

  static List<String> fallbackFamilies({required bool isKm}) =>
      isKm ? fontFallbackKm : fontFallbackEn;

  static TextStyle _style({
    required bool isKm,
    required double size,
    FontWeight weight = FontWeight.w400,
    Color color = dark,
    double? tracking,
  }) {
    // Khmer stacks vowels/subscripts above and below: needs more line height.
    final height = isKm ? 1.55 : (size >= 28 ? 1.15 : 1.3);
    return TextStyle(
      fontFamily: primaryFontFamily(isKm: isKm),
      fontFamilyFallback: fallbackFamilies(isKm: isKm),
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: isKm ? 0 : (tracking ?? 0),
      leadingDistribution: TextLeadingDistribution.even,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  /// Apple text styles mapped onto Material slots.
  static TextTheme buildTextTheme({bool isKm = false}) => TextTheme(
        // Large numbers (amounts)
        displayLarge: _style(isKm: isKm, size: 40, weight: FontWeight.w700, tracking: -0.8),
        displayMedium: _style(isKm: isKm, size: 32, weight: FontWeight.w700, tracking: -0.6),
        displaySmall: _style(isKm: isKm, size: 28, weight: FontWeight.w700, tracking: -0.5),
        // Large title / Title 1 / Title 3
        headlineLarge: _style(isKm: isKm, size: 34, weight: FontWeight.w700, tracking: -0.6),
        headlineMedium: _style(isKm: isKm, size: 22, weight: FontWeight.w700, tracking: -0.3),
        headlineSmall: _style(isKm: isKm, size: 20, weight: FontWeight.w600, tracking: -0.2),
        // Headline / Body-row / Subheadline
        titleLarge: _style(isKm: isKm, size: 17, weight: FontWeight.w600, tracking: -0.2),
        titleMedium: _style(isKm: isKm, size: 16, weight: FontWeight.w500, tracking: -0.15),
        titleSmall: _style(isKm: isKm, size: 15, weight: FontWeight.w600, tracking: -0.1),
        // Body / Callout / Footnote
        bodyLarge: _style(isKm: isKm, size: 17, tracking: -0.2),
        bodyMedium: _style(isKm: isKm, size: 15, color: textSecondary, tracking: -0.1),
        bodySmall: _style(isKm: isKm, size: 13, color: textSecondary),
        // Buttons / captions
        labelLarge: _style(isKm: isKm, size: 17, weight: FontWeight.w600, color: white, tracking: -0.2),
        labelMedium: _style(isKm: isKm, size: 13, weight: FontWeight.w600),
        labelSmall: _style(isKm: isKm, size: 11, weight: FontWeight.w500, color: textSecondary),
      );

  static ThemeData themeFor({bool isKm = false}) {
    // Merge with the platform typography first, so every component style
    // below (buttons, tab labels, snackbars…) also gets the system font
    // (SF Pro on iPhone) instead of an unset family.
    final tt = ThemeData(
      useMaterial3: true,
      fontFamily: primaryFontFamily(isKm: isKm),
      fontFamilyFallback: fallbackFamilies(isKm: isKm),
      textTheme: buildTextTheme(isKm: isKm),
    ).textTheme;
    final radius = BorderRadius.circular(radiusMedium);
    final buttonShape = RoundedRectangleBorder(borderRadius: radius);

    return ThemeData(
      useMaterial3: true,
      fontFamily: primaryFontFamily(isKm: isKm),
      fontFamilyFallback: fallbackFamilies(isKm: isKm),
      scaffoldBackgroundColor: lightGray,
      splashFactory: NoSplash.splashFactory, // iOS: highlight, no ripples
      highlightColor: dark.withValues(alpha: 0.05),
      colorScheme: const ColorScheme(
        brightness: Brightness.light,
        primary: dark,
        onPrimary: white,
        secondary: dark,
        onSecondary: white,
        surface: white,
        onSurface: dark,
        onSurfaceVariant: textSecondary,
        surfaceContainerHighest: lightGray,
        surfaceContainerHigh: white,
        surfaceContainer: white,
        surfaceContainerLow: white,
        surfaceTint: Colors.transparent,
        error: error,
        onError: white,
        outline: border,
        outlineVariant: border,
      ),
      cupertinoOverrideTheme: const CupertinoThemeData(
        primaryColor: dark,
        brightness: Brightness.light,
      ),
      textTheme: tt,
      iconTheme: const IconThemeData(color: dark, size: 22),
      dividerTheme: const DividerThemeData(color: border, thickness: 0.6, space: 0.6),
      appBarTheme: AppBarTheme(
        backgroundColor: lightGray,
        foregroundColor: dark,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: tt.titleLarge,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: dark,
        textColor: dark,
        titleTextStyle: tt.bodyLarge,
        subtitleTextStyle: tt.bodySmall,
        minVerticalPadding: 10,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: dark,
          foregroundColor: white,
          disabledBackgroundColor: border,
          disabledForegroundColor: gray,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size(48, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: buttonShape,
          textStyle: tt.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        // iOS "tinted/gray" button: faint fill that works on white and grey.
        style: OutlinedButton.styleFrom(
          backgroundColor: dark.withValues(alpha: 0.06),
          foregroundColor: dark,
          side: BorderSide.none,
          elevation: 0,
          minimumSize: const Size(48, 50),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: buttonShape,
          textStyle: tt.titleLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: dark,
          minimumSize: const Size(48, 44),
          textStyle: tt.titleSmall,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: dark,
          minimumSize: const Size(44, 44),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: dark,
        foregroundColor: white,
        elevation: 2,
        focusElevation: 2,
        hoverElevation: 3,
        highlightElevation: 3,
        shape: const StadiumBorder(),
        // Compact pill: present, but never covering the content.
        iconSize: 20,
        extendedSizeConstraints: const BoxConstraints.tightFor(height: 44),
        extendedPadding: const EdgeInsets.symmetric(horizontal: 16),
        extendedIconLabelSpacing: 6,
        extendedTextStyle: tt.labelLarge?.copyWith(fontSize: 15),
      ),
      cardTheme: CardThemeData(
        color: white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusLarge)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightGray,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        labelStyle: tt.bodyMedium,
        floatingLabelStyle: tt.bodySmall?.copyWith(color: dark),
        hintStyle: tt.bodyLarge?.copyWith(color: gray),
        helperStyle: tt.bodySmall,
        errorStyle: tt.bodySmall?.copyWith(color: error),
        border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: dark, width: 1),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: error, width: 1.2),
        ),
      ),
      // iOS-like segmented control look for any Material SegmentedButton.
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? white : border),
          foregroundColor: const WidgetStatePropertyAll(dark),
          iconColor: const WidgetStatePropertyAll(dark),
          side: const WidgetStatePropertyAll(BorderSide(color: border, width: 2)),
          minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
          textStyle: WidgetStatePropertyAll(tt.titleSmall),
          shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(9))),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: white,
        side: const BorderSide(color: border),
        shape: const StadiumBorder(),
        labelStyle: tt.titleSmall?.copyWith(fontWeight: FontWeight.w500),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? success : border),
        thumbColor: const WidgetStatePropertyAll(white),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        elevation: 0,
        height: 58,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 24,
            color: s.contains(WidgetState.selected) ? dark : gray,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => tt.labelSmall?.copyWith(
            fontSize: 10.5,
            fontWeight:
                s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
            color: s.contains(WidgetState.selected) ? dark : textSecondary,
          ),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: white,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: border,
        dragHandleSize: Size(36, 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusLarge)),
        titleTextStyle: tt.titleLarge,
        contentTextStyle: tt.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: dark,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: radius),
        contentTextStyle: tt.titleSmall?.copyWith(color: white, fontWeight: FontWeight.w500),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: white,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: tt.bodyLarge,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: dark),
      datePickerTheme: const DatePickerThemeData(
        backgroundColor: white,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }

  static ThemeData get lightTheme => themeFor(isKm: false);
}
