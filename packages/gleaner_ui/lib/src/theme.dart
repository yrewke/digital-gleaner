import 'package:flutter/material.dart';
import 'package:gleaner_core/gleaner_core.dart';

import 'tokens.dart';

class GleanerTheme {
  static const latin = 'DSLatin';
  static const arabicPixel = 'DSArabicPixel';

  static ThemeData build({
    required ThemeChoice theme,
    FontMode fontMode = FontMode.mixed,
  }) {
    final brightness = theme == ThemeChoice.dark
        ? Brightness.dark
        : Brightness.light;
    final colors = GTokens(brightness);

    TextStyle style(double size) {
      final pixel =
          fontMode == FontMode.pixel ||
          (fontMode == FontMode.mixed && size >= 24);
      return TextStyle(
        color: colors.ink,
        fontSize: size,
        fontWeight: FontWeight.w400,
        height: 1.6,
        letterSpacing: 0,
        fontFamily: pixel ? latin : null,
        fontFamilyFallback: pixel ? const [arabicPixel] : null,
        package: pixel ? 'gleaner_ui' : null,
      );
    }

    return ThemeData(
      brightness: brightness,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: colors.ink,
        onPrimary: colors.bg,
        secondary: colors.ink,
        onSecondary: colors.bg,
        error: colors.ink,
        onError: colors.bg,
        surface: colors.bg,
        onSurface: colors.ink,
        outline: colors.a2,
        outlineVariant: colors.a3,
        shadow: colors.bg,
        scrim: colors.bg,
        surfaceTint: colors.bg,
      ),
      scaffoldBackgroundColor: colors.bg,
      dividerColor: colors.a3,
      focusColor: colors.a3,
      hoverColor: colors.a4,
      inputDecorationTheme: InputDecorationThemeData(
        constraints: BoxConstraints(minHeight: GTokens.touchTarget.height),
      ),
      splashFactory: NoSplash.splashFactory,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.ink,
        selectionColor: colors.a2,
        selectionHandleColor: colors.ink,
      ),
    ).copyWith(
      textTheme: TextTheme(
        displayLarge: style(48),
        displayMedium: style(32),
        displaySmall: style(32),
        headlineLarge: style(32),
        headlineMedium: style(32),
        headlineSmall: style(32),
        titleLarge: style(16),
        titleMedium: style(15),
        titleSmall: style(14),
        bodyLarge: style(16),
        bodyMedium: style(14),
        bodySmall: style(12),
        labelLarge: style(15),
        labelMedium: style(13),
        labelSmall: style(11),
      ),
    );
  }
}
