import 'package:flutter/material.dart';

/// Motion tokens: 150–200 ms ease-out, honoring the reduced-motion setting.
abstract final class Motion {
  /// Small transitions: chips, color changes, small fades.
  static const fast = Duration(milliseconds: 150);

  /// Standard transitions: screens, panels, sheets.
  static const normal = Duration(milliseconds: 200);

  static const Curve curve = Curves.easeOut;

  /// Returns [duration], or a near-instant duration when the user has
  /// reduced motion enabled.
  static Duration of(BuildContext context, [Duration duration = normal]) {
    return MediaQuery.disableAnimationsOf(context)
        ? const Duration(milliseconds: 1)
        : duration;
  }
}
