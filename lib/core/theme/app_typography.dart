import 'package:flutter/material.dart';

/// Type ramp: 28 / 20 / 15 / 13.
///
/// Lora is used for heading roles only. Every other role — and therefore
/// every Material component (dialogs, menus, inputs, snackbars, date
/// picker, calendar) — resolves to Inter. All roles are defined so nothing
/// can fall back to a system font.
abstract final class AppTypography {
  static const _serif = 'Lora';
  static const _sans = 'Inter';

  static const double display = 28; // screen titles
  static const double title = 20; // section titles
  static const double body = 15; // body text
  static const double caption = 13; // captions, labels

  static TextStyle _serifStyle(
    double size, {
    FontWeight? weight,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: _serif,
      fontSize: size,
      height: 1.25,
      fontWeight: weight ?? FontWeight.w600,
      color: color,
    );
  }

  static TextStyle _sansStyle(
    double size, {
    FontWeight? weight,
    Color? color,
    double? height,
  }) {
    return TextStyle(
      fontFamily: _sans,
      fontSize: size,
      height: height ?? 1.45,
      fontWeight: weight ?? FontWeight.w400,
      color: color,
    );
  }

  static TextTheme textTheme(Color text, Color muted) {
    return TextTheme(
      // Heading roles — the active serif. Sizes are pinned to the ramp.
      displayLarge: _serifStyle(display, color: text),
      displayMedium: _serifStyle(display, color: text),
      displaySmall: _serifStyle(display, color: text),
      headlineLarge: _serifStyle(display, color: text),
      headlineMedium: _serifStyle(display, color: text),
      headlineSmall: _serifStyle(display, color: text),
      titleLarge: _serifStyle(title, color: text),

      // Everything below is Inter.
      titleMedium: _sansStyle(body, weight: FontWeight.w600, height: 1.35, color: text),
      titleSmall: _sansStyle(body, weight: FontWeight.w500, height: 1.35, color: text),
      bodyLarge: _sansStyle(body, color: text),
      bodyMedium: _sansStyle(body, color: text),
      bodySmall: _sansStyle(caption, height: 1.4, color: muted),
      labelLarge: _sansStyle(body, weight: FontWeight.w500, height: 1.2, color: text),
      labelMedium: _sansStyle(caption, weight: FontWeight.w500, height: 1.3, color: muted),
      labelSmall: _sansStyle(caption, weight: FontWeight.w500, height: 1.3, color: muted),
    );
  }
}
