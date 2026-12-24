import 'package:flutter/material.dart';

/// Semantic colors of the quiet paper-notebook design.
///
/// Provided as a [ThemeExtension] so widgets always read the palette that
/// matches the active light/dark [ThemeData] instead of importing constants.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.text,
    required this.muted,
    required this.border,
    required this.accent,
    required this.sage,
    required this.deepRed,
  });

  /// App canvas behind everything.
  final Color background;

  /// Cards, panels, sheets, bars.
  final Color surface;

  /// Primary text.
  final Color text;

  /// Secondary text and inactive icons.
  final Color muted;

  /// 1px hairlines and card outlines.
  final Color border;

  /// Terracotta — primary actions, today, progress. Nothing else.
  final Color accent;

  /// Sage green — completed work.
  final Color sage;

  /// Deep red — overdue work.
  final Color deepRed;

  static const light = AppColors(
    background: Color(0xFFFAF9F5),
    surface: Color(0xFFFFFFFF),
    text: Color(0xFF1F1E1D),
    muted: Color(0xFF6B6A63),
    border: Color(0xFFE8E6DC),
    accent: Color(0xFFC6613F),
    sage: Color(0xFF6F8F6A),
    deepRed: Color(0xFFB3423A),
  );

  static const dark = AppColors(
    background: Color(0xFF262624),
    surface: Color(0xFF30302E),
    text: Color(0xFFF5F4EF),
    muted: Color(0xFFA6A49B),
    border: Color(0xFF44433F),
    accent: Color(0xFFD97757),
    sage: Color(0xFF6F8F6A),
    deepRed: Color(0xFFB3423A),
  );

  @override
  AppColors copyWith({
    Color? background,
    Color? surface,
    Color? text,
    Color? muted,
    Color? border,
    Color? accent,
    Color? sage,
    Color? deepRed,
  }) {
    return AppColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      text: text ?? this.text,
      muted: muted ?? this.muted,
      border: border ?? this.border,
      accent: accent ?? this.accent,
      sage: sage ?? this.sage,
      deepRed: deepRed ?? this.deepRed,
    );
  }

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      border: Color.lerp(border, other.border, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      sage: Color.lerp(sage, other.sage, t)!,
      deepRed: Color.lerp(deepRed, other.deepRed, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppColors &&
      other.background == background &&
      other.surface == surface &&
      other.text == text &&
      other.muted == muted &&
      other.border == border &&
      other.accent == accent &&
      other.sage == sage &&
      other.deepRed == deepRed;

  @override
  int get hashCode => Object.hash(
      background, surface, text, muted, border, accent, sage, deepRed);
}

extension AppColorsContext on BuildContext {
  /// The palette of the active theme.
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
