import 'package:flutter/material.dart';

/// Layout tokens: spacing in multiples of 4, radii, content width.
abstract final class Layout {
  /// Wide screens get the sidebar, narrow ones the bottom bar.
  static const double sidebarBreakpoint = 900;

  /// Max width of centered screen content.
  static const double contentMaxWidth = 860;

  static const double radiusCard = 12;
  static const double radiusButton = 8;

  // Spacing scale — always multiples of 4.
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s8 = 32;
  static const double s10 = 40;
  static const double s12 = 48;
}

/// Centers screen content and caps it at [Layout.contentMaxWidth].
class ContentBox extends StatelessWidget {
  const ContentBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: Layout.contentMaxWidth),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
