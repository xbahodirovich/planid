import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// Light and dark ThemeData for the quiet paper-notebook design:
/// 1px borders instead of shadows, radius 12 cards / 8 buttons, terracotta
/// reserved for primary actions.
abstract final class AppTheme {
  static ThemeData light({String? headingFont}) =>
      _theme(AppColors.light, Brightness.light, headingFont);
  static ThemeData dark({String? headingFont}) =>
      _theme(AppColors.dark, Brightness.dark, headingFont);

  static ThemeData _theme(
    AppColors c,
    Brightness brightness,
    String? headingFont,
  ) {
    final onAccent = brightness == Brightness.light
        ? Colors.white
        : AppColors.dark.background;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: c.accent,
      onPrimary: onAccent,
      secondary: c.accent,
      onSecondary: onAccent,
      primaryContainer: Color.lerp(c.accent, c.background, 0.85)!,
      onPrimaryContainer: Color.lerp(c.accent, c.text, 0.6)!,
      secondaryContainer: Color.lerp(c.accent, c.background, 0.85)!,
      onSecondaryContainer: Color.lerp(c.accent, c.text, 0.6)!,
      error: brightness == Brightness.light
          ? const Color(0xFFB3402A)
          : const Color(0xFFF2B8B5),
      onError: brightness == Brightness.light
          ? Colors.white
          : const Color(0xFF601410),
      surface: c.background,
      onSurface: c.text,
      onSurfaceVariant: c.muted,
      outline: c.border,
      outlineVariant: c.border,
      surfaceTint: Colors.transparent,
      surfaceContainerHighest: c.surface,
    );

    final textTheme = AppTypography.textTheme(c.text, c.muted, headingFont: headingFont);
    final side = BorderSide(color: c.border);
    final buttonShape = WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      extensions: [c],
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
      cardColor: c.surface,
      splashFactory: InkRipple.splashFactory,
      textTheme: textTheme,
      dividerColor: c.border,
      dividerTheme: DividerThemeData(color: c.border, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: side,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        elevation: 0,
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: side,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.surface,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        contentTextStyle: textTheme.bodyMedium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: side,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: side,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: side,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c.accent),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStatePropertyAll(colorScheme.primary),
          foregroundColor: WidgetStatePropertyAll(colorScheme.onPrimary),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
          shape: buttonShape,
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(c.text),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
          shape: buttonShape,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(c.text),
          textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
          side: WidgetStatePropertyAll(BorderSide(color: c.border)),
          shape: buttonShape,
        ),
      ),
      iconTheme: IconThemeData(color: c.muted, size: 20),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.background,
        surfaceTintColor: Colors.transparent,
        indicatorColor: c.surface,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? c.text : c.muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w400,
            color: states.contains(WidgetState.selected) ? c.text : c.muted,
          ),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: side,
        ),
      ),
    );
  }
}
