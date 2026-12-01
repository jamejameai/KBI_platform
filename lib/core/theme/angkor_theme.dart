import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// KBI Platform design tokens — Soft Quiet Luxury (via UI/UX Pro Max).
///
/// Rules:
///  * Neutral first: grouped light-gray canvas (#F3F5F3), pure white surfaces,
///    deep ink typography & Lucide icons (#171A18), ultra-thin 0.75px soft mist
///    outer hairlines ([boxBorder]) and zero inner borders on icon tiles.
///  * One meaning per colour: [success] = money in / profit, [error] = loss /
///    destructive, [warning] = low-stock / unread order indicator only.
///  * Calm hierarchy: clarity comes from generous spacing, typography, soft
///    tonal icon fills, and whisper-thin outer edges.
class AngkorTheme {
  // Neutrals
  static const Color white = Color(0xFFFFFFFF);
  static const Color dark = Color(0xFF171A18); // primary ink label, buttons, icons
  /// Secondary text (≥ 4.5:1 on white and on [lightGray]).
  static const Color textSecondary = Color(0xFF5F6661);
  /// Tertiary: placeholders, disabled, subtle chevrons (non-text ≥ 3:1).
  static const Color gray = Color(0xFF858C87);
  static const Color lightGray = Color(0xFFF3F5F3); // grouped background
  static const Color surfaceSubtle = Color(0xFFF3F6F3); // borderless soft icon tint
  static const Color border = Color(0xFFE7ECE8); // internal hairline dividers
  /// Soft mist outer hairline for cards and feature boxes (0.75px).
  static const Color boxBorder = Color(0xFFE4E9E5);
  /// Gentle emphasis hairline for featured card & pressed highlight.
  static const Color boxBorderStrong = Color(0xFFD2DBD4);
  /// Default card border width — balanced quiet-luxury hairline.
  static const double cardBorderWidth = 0.75;

  // Meaning colours (used sparingly)
  static const Color success = Color(0xFF2E7D32);
  static const Color error = Color(0xFFC62828);
  static const Color warning = Color(0xFFEF6C00);

  // Brand & derived tones (strictly from the KBI palette)
  static const Color lightGreen = Color(0xFFA9D2B4);
  static const Color green = lightGreen;
  static const Color paleGreen = Color(0xFFDCEBDD);
  static const Color emeraldDeep = Color(0xFF1A3A24);
  static const Color sage = Color(0xFF4F9A58);
  static const Color mutedText = gray;

  /// Quietly luxurious dark hero surface gradient.
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [dark, emeraldDeep],
  );

  /// Cards are flat white surfaces on [lightGray] — no card shadows.
  static const List<BoxShadow> cardShadow = [];

  /// Subtle floating shadow for floating action buttons and sheets only.
  static final List<BoxShadow> fabShadow = [
    BoxShadow(
      color: dark.withValues(alpha: 0.16),
      blurRadius: 16,
      offset: const Offset(0, 6),
    ),
  ];

  /// Soft ambient elevation for the borderless floating capsule footer.
  static final List<BoxShadow> floatingBarShadow = [
    BoxShadow(
      color: dark.withValues(alpha: 0.09),
      blurRadius: 24,
      offset: const Offset(0, 8),
    ),
    BoxShadow(
      color: dark.withValues(alpha: 0.04),
      blurRadius: 6,
      offset: const Offset(0, 2),
    ),
  ];

  /// Chart palette anchored in neutral ink + one brand green + muted tones.
  static const List<Color> chartPalette = [
    dark,
    success,
    textSecondary,
    gray,
    sage,
    lightGreen,
  ];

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

  // One corner-radius scale: 12 / 16 / 24
  static const double radiusSmall = 12.0;
  static const double radiusMedium = 16.0;
  static const double radiusLarge = 16.0;
  static const double radiusXL = 24.0;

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
    // Khmer stacks vowels/subscripts above and below: needs generous line height.
    final height = isKm ? 1.55 : (size >= 28 ? 1.15 : 1.32);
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

  /// Typography restricted to three weights: regular (w400), semibold (w600), bold (w700).
  static TextTheme buildTextTheme({bool isKm = false}) => TextTheme(
        // Large numbers (amounts)
        displayLarge: _style(
            isKm: isKm, size: 40, weight: FontWeight.w700, tracking: -0.8),
        displayMedium: _style(
            isKm: isKm, size: 32, weight: FontWeight.w700, tracking: -0.6),
        displaySmall: _style(
            isKm: isKm, size: 28, weight: FontWeight.w700, tracking: -0.5),
        // Large title / Title 1 / Title 3
        headlineLarge: _style(
            isKm: isKm, size: 34, weight: FontWeight.w700, tracking: -0.6),
        headlineMedium: _style(
            isKm: isKm, size: 22, weight: FontWeight.w700, tracking: -0.3),
        headlineSmall: _style(
            isKm: isKm, size: 20, weight: FontWeight.w600, tracking: -0.2),
        // Headline / Body-row / Subheadline
        titleLarge: _style(
            isKm: isKm, size: 17, weight: FontWeight.w600, tracking: -0.2),
        titleMedium: _style(
            isKm: isKm, size: 16, weight: FontWeight.w600, tracking: -0.15),
        titleSmall: _style(
            isKm: isKm, size: 15, weight: FontWeight.w600, tracking: -0.1),
        // Body / Callout / Footnote
        bodyLarge: _style(
            isKm: isKm, size: 17, weight: FontWeight.w400, tracking: -0.2),
        bodyMedium: _style(
            isKm: isKm,
            size: 15,
            weight: FontWeight.w400,
            color: textSecondary,
            tracking: -0.1),
        bodySmall: _style(
            isKm: isKm, size: 13, weight: FontWeight.w400, color: textSecondary),
        // Buttons / captions
        labelLarge: _style(
            isKm: isKm,
            size: 17,
            weight: FontWeight.w600,
            color: white,
            tracking: -0.2),
        labelMedium:
            _style(isKm: isKm, size: 13, weight: FontWeight.w600),
        labelSmall: _style(
            isKm: isKm, size: 11, weight: FontWeight.w400, color: textSecondary),
      );

  static ThemeData themeFor({bool isKm = false}) {
    final tt = ThemeData(
      useMaterial3: true,
      fontFamily: primaryFontFamily(isKm: isKm),
      fontFamilyFallback: fallbackFamilies(isKm: isKm),
      textTheme: buildTextTheme(isKm: isKm),
    ).textTheme;
    final radius = BorderRadius.circular(radiusSmall);
    final buttonShape = RoundedRectangleBorder(borderRadius: radius);

    return ThemeData(
      useMaterial3: true,
      fontFamily: primaryFontFamily(isKm: isKm),
      fontFamilyFallback: fallbackFamilies(isKm: isKm),
      scaffoldBackgroundColor: lightGray,
      splashFactory: NoSplash.splashFactory,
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
        outline: boxBorder,
        outlineVariant: border,
      ),
      cupertinoOverrideTheme: const CupertinoThemeData(
        primaryColor: dark,
        brightness: Brightness.light,
      ),
      textTheme: tt,
      iconTheme: const IconThemeData(color: dark, size: 20),
      dividerTheme:
          const DividerThemeData(color: border, thickness: 0.6, space: 0.6),
      appBarTheme: AppBarTheme(
        backgroundColor: lightGray,
        foregroundColor: dark,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: tt.titleLarge,
        iconTheme: const IconThemeData(color: dark, size: 20),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: dark,
        textColor: dark,
        titleTextStyle: tt.bodyLarge,
        subtitleTextStyle: tt.bodySmall,
        minVerticalPadding: 12,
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
        // Soft quiet-luxury secondary button.
        style: OutlinedButton.styleFrom(
          backgroundColor: white,
          foregroundColor: dark,
          side: const BorderSide(color: boxBorder, width: cardBorderWidth),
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
          iconSize: 20,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: dark,
        foregroundColor: white,
        elevation: 3,
        focusElevation: 3,
        hoverElevation: 4,
        highlightElevation: 4,
        shape: const StadiumBorder(),
        iconSize: 20,
        extendedSizeConstraints: const BoxConstraints.tightFor(height: 46),
        extendedPadding: const EdgeInsets.symmetric(horizontal: 18),
        extendedIconLabelSpacing: 8,
        extendedTextStyle: tt.labelLarge?.copyWith(fontSize: 15),
      ),
      cardTheme: CardThemeData(
        color: white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          side: const BorderSide(color: boxBorder, width: cardBorderWidth),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: lightGray,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        labelStyle: tt.bodyMedium,
        floatingLabelStyle:
            tt.bodySmall?.copyWith(color: dark, fontWeight: FontWeight.w600),
        hintStyle: tt.bodyLarge?.copyWith(color: gray),
        helperStyle: tt.bodySmall,
        errorStyle: tt.bodySmall?.copyWith(color: error),
        border: const _FilledInputBorder(radius: radiusSmall),
        enabledBorder: const _FilledInputBorder(radius: radiusSmall),
        focusedBorder:
            const _FilledInputBorder(radius: radiusSmall, focusColor: dark),
        errorBorder:
            const _FilledInputBorder(radius: radiusSmall, focusColor: error),
        focusedErrorBorder:
            const _FilledInputBorder(radius: radiusSmall, focusColor: error),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? white : border),
          foregroundColor: const WidgetStatePropertyAll(dark),
          iconColor: const WidgetStatePropertyAll(dark),
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          textStyle: WidgetStatePropertyAll(tt.titleSmall),
          shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: lightGray,
        selectedColor: dark,
        shape: const StadiumBorder(),
        labelStyle: tt.titleSmall?.copyWith(fontWeight: FontWeight.w400),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      switchTheme: SwitchThemeData(
        trackColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? dark : border),
        thumbColor: const WidgetStatePropertyAll(white),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        elevation: 0,
        height: 60,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            size: 24,
            color: s.contains(WidgetState.selected) ? dark : gray,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => tt.labelSmall?.copyWith(
            fontSize: 11,
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w400,
            color: s.contains(WidgetState.selected) ? dark : textSecondary,
          ),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: white,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        showDragHandle: true,
        dragHandleColor: border,
        dragHandleSize: Size(36, 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusXL)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusLarge)),
        titleTextStyle: tt.titleLarge,
        contentTextStyle: tt.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: dark,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: radius),
        contentTextStyle:
            tt.titleSmall?.copyWith(color: white, fontWeight: FontWeight.w400),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: white,
        surfaceTintColor: Colors.transparent,
        elevation: 6,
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

/// Borderless filled input shape with an ink bottom focus bar when active.
class _FilledInputBorder extends UnderlineInputBorder {
  const _FilledInputBorder({required this.radius, this.focusColor});

  final double radius;
  final Color? focusColor;

  @override
  BorderRadius get borderRadius => BorderRadius.circular(radius);

  @override
  bool get isOutline => true;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  _FilledInputBorder scale(double t) =>
      _FilledInputBorder(radius: radius * t, focusColor: focusColor);

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0.0,
    double gapPercentage = 0.0,
    TextDirection? textDirection,
  }) {
    if (focusColor == null) return;
    final paint = Paint()
      ..color = focusColor!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(0.6), Radius.circular(radius)),
      paint,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _FilledInputBorder &&
          other.radius == radius &&
          other.focusColor == focusColor;

  @override
  int get hashCode => Object.hash(radius, focusColor);
}
