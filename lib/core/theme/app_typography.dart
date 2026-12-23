import 'package:flutter/material.dart';

/// Type ramp: 28 / 20 / 15 / 13.
///
/// Source Serif 4 for headings, Inter for everything else.
abstract final class AppTypography {
  static const _serif = 'SourceSerif4';
  static const _sans = 'Inter';

  static const double display = 28; // screen titles
  static const double title = 20; // section titles
  static const double body = 15; // body text
  static const double caption = 13; // captions, labels

  static TextTheme textTheme(Color text, Color muted) {
    return TextTheme(
      // 28 — screen titles.
      headlineSmall: TextStyle(
        fontFamily: _serif,
        fontSize: display,
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: text,
      ),
      // 20 — section titles.
      titleLarge: TextStyle(
        fontFamily: _serif,
        fontSize: title,
        height: 1.3,
        fontWeight: FontWeight.w600,
        color: text,
      ),
      // 15 semibold — card and list item titles.
      titleMedium: TextStyle(
        fontFamily: _sans,
        fontSize: body,
        height: 1.35,
        fontWeight: FontWeight.w600,
        color: text,
      ),
      // 15 — body.
      bodyLarge: TextStyle(
        fontFamily: _sans,
        fontSize: body,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: text,
      ),
      bodyMedium: TextStyle(
        fontFamily: _sans,
        fontSize: body,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: text,
      ),
      // 13 — captions and helper text.
      bodySmall: TextStyle(
        fontFamily: _sans,
        fontSize: caption,
        height: 1.4,
        fontWeight: FontWeight.w400,
        color: muted,
      ),
      // 15 medium — button labels.
      labelLarge: TextStyle(
        fontFamily: _sans,
        fontSize: body,
        height: 1.2,
        fontWeight: FontWeight.w500,
        color: text,
      ),
      // 13 medium — chips and list metadata.
      labelMedium: TextStyle(
        fontFamily: _sans,
        fontSize: caption,
        height: 1.3,
        fontWeight: FontWeight.w500,
        color: muted,
      ),
      labelSmall: TextStyle(
        fontFamily: _sans,
        fontSize: caption,
        height: 1.3,
        fontWeight: FontWeight.w500,
        color: muted,
      ),
    );
  }
}
