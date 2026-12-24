import 'package:flutter/material.dart';

/// Go-Ye brand palette (from docs/MASTER_SPEC.md):
/// navy, green, red, on white.
abstract final class GoYeColors {
  static const Color navy = Color(0xFF102A56);
  static const Color navyDark = Color(0xFF071A3A);
  static const Color navyLight = Color(0xFF1E4488);
  static const Color green = Color(0xFF1E7B34);
  static const Color greenLight = Color(0xFF2E9B48);
  static const Color red = Color(0xFFB3261E);
  static const Color white = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFF6F7F9);
  static const Color textMuted = Color(0xFF5B6472);

  /// A filled dot or a chip that must read as "off" without being invisible.
  static const Color surfaceAlt = Color(0xFFE3E7ED);
}

/// High-contrast, large-touch-target theme ("as easy as WhatsApp").
abstract final class GoYeTheme {
  static const double minTouchTarget = 48;

  static ThemeData light() {
    final ColorScheme scheme = ColorScheme.fromSeed(
      seedColor: GoYeColors.navy,
      primary: GoYeColors.navy,
      secondary: GoYeColors.green,
      error: GoYeColors.red,
      surface: GoYeColors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: GoYeColors.white,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
      textTheme: const TextTheme(
        displaySmall: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w700,
          color: GoYeColors.navy,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: GoYeColors.navy,
        ),
        bodyLarge: TextStyle(fontSize: 17, height: 1.45),
        bodyMedium: TextStyle(fontSize: 15, height: 1.45),
        labelMedium: TextStyle(fontSize: 13, color: GoYeColors.textMuted),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, minTouchTarget),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
