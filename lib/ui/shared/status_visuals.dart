import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../logic/node_visual.dart';

/// Color for a node's border, progress bar and incoming connector line.
Color statusColor(BuildContext context, NodeVisualKind kind) {
  final colors = context.colors;
  return switch (kind) {
    NodeVisualKind.notStarted => colors.muted,
    NodeVisualKind.inProgress => colors.accent,
    NodeVisualKind.done => colors.sage,
    NodeVisualKind.overdue => colors.deepRed,
  };
}

/// Icon paired with the color, so color is never the only signal.
IconData statusIcon(NodeVisualKind kind) {
  return switch (kind) {
    NodeVisualKind.notStarted => Icons.radio_button_unchecked,
    NodeVisualKind.inProgress => Icons.adjust,
    NodeVisualKind.done => Icons.check_circle,
    NodeVisualKind.overdue => Icons.schedule,
  };
}

/// Status glyph with tap-to-cycle, used by list rows.
class StatusGlyph extends StatelessWidget {
  const StatusGlyph({
    super.key,
    required this.kind,
    this.size = 18,
    this.onTap,
  });

  final NodeVisualKind kind;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final glyph = Icon(
      statusIcon(kind),
      size: size,
      color: statusColor(context, kind),
    );
    if (onTap == null) return glyph;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: glyph,
      ),
    );
  }
}
