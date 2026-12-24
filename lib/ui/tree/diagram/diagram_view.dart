import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/database/database.dart';
import '../../../logic/diagram_layout.dart';
import '../../../logic/providers.dart';
import '../../../logic/progress.dart';
import '../../detail/detail_panel.dart';
import '../../shared/node_action_bar.dart';

/// Pan/zoom canvas: goals branch right, connectors curve between nodes.
class DiagramView extends ConsumerStatefulWidget {
  const DiagramView({super.key, required this.nodes});

  final List<Node> nodes;

  @override
  ConsumerState<DiagramView> createState() => _DiagramViewState();
}

class _DiagramViewState extends ConsumerState<DiagramView> {
  final TransformationController _transformation = TransformationController();
  bool _fittedOnce = false;

  @override
  void dispose() {
    _transformation.dispose();
    super.dispose();
  }

  void _fitToScreen(Size contentSize, Size viewportSize) {
    if (contentSize == Size.zero) return;
    final scale = (viewportSize.width / (contentSize.width + 48))
        .clamp(0.15, viewportSize.height / (contentSize.height + 48))
        .clamp(0.15, 1.0);
    final dx = (viewportSize.width - contentSize.width * scale) / 2;
    final dy = (viewportSize.height - contentSize.height * scale) / 2;
    _transformation.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final selectedId = ref.watch(selectedNodeIdProvider);
    final layout = computeDiagramLayout(
      widget.nodes,
      ref.watch(treeExpansionProvider),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // Fit once, when the diagram first appears.
        if (!_fittedOnce && layout.nodes.isNotEmpty) {
          _fittedOnce = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _fitToScreen(layout.size, constraints.biggest);
            }
          });
        }

        return Stack(
          children: [
            InteractiveViewer(
              transformationController: _transformation,
              constrained: false,
              boundaryMargin: const EdgeInsets.all(400),
              minScale: 0.1,
              maxScale: 3,
              child: SizedBox(
                width: layout.size.width,
                // Extra room below so the selected node's action bar stays
                // inside the canvas and remains tappable.
                height:
                    layout.size.height + (selectedId == null ? 0 : 64),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        size: layout.size,
                        painter: _EdgePainter(
                          edges: layout.edges,
                          color: colors.muted,
                          selectedId: selectedId,
                          nodeById: {
                            for (final n in layout.nodes) n.node.id: n,
                          },
                        ),
                      ),
                    ),
                    for (final item in layout.nodes) ...[
                      Positioned(
                        left: item.left,
                        top: item.top,
                        width: DiagramMetrics.nodeWidth,
                        height: DiagramMetrics.nodeHeight,
                        child: _DiagramCard(
                          layout: item,
                          selected: item.node.id == selectedId,
                          progress: leafProgress(widget.nodes, item.node.id),
                          hasChildren: _hasChildren(item.node),
                          expanded: !ref
                              .watch(treeExpansionProvider)
                              .contains(item.node.id),
                          onToggle: () {
                            final collapsed =
                                ref.read(treeExpansionProvider);
                            final notifier = ref.read(
                              treeExpansionProvider.notifier,
                            );
                            collapsed.contains(item.node.id)
                                ? notifier.expand(item.node.id)
                                : notifier.collapse(item.node.id);
                          },
                        ),
                      ),
                      // Action bar under the selected node.
                      if (item.node.id == selectedId)
                        Positioned(
                          left: item.left,
                          top: item.bottom + 4,
                          child: NodeActionBar(node: item.node, compact: true),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            // Fit to screen.
            Positioned(
              right: Layout.s3,
              bottom: Layout.s3,
              child: IconButton.filledTonal(
                tooltip: 'Fit to screen',
                onPressed: () => _fitToScreen(layout.size, constraints.biggest),
                icon: const Icon(Icons.fit_screen_outlined, size: 20),
              ),
            ),
          ],
        );
      },
    );
  }

  bool _hasChildren(Node node) => widget.nodes.any((n) => n.parentId == node.id);
}

class _EdgePainter extends CustomPainter {
  const _EdgePainter({
    required this.edges,
    required this.color,
    required this.selectedId,
    required this.nodeById,
  });

  final List<DiagramEdge> edges;
  final Color color;
  final String? selectedId;
  final Map<String, DiagramNodeLayout> nodeById;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = color;

    for (final edge in edges) {
      final path = Path()
        ..moveTo(edge.from.dx, edge.from.dy)
        ..cubicTo(
          edge.from.dx + DiagramMetrics.horizontalGap / 2,
          edge.from.dy,
          edge.to.dx - DiagramMetrics.horizontalGap / 2,
          edge.to.dy,
          edge.to.dx,
          edge.to.dy,
        );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_EdgePainter old) =>
      old.edges != edges || old.color != color || old.selectedId != selectedId;
}

class _DiagramCard extends ConsumerWidget {
  const _DiagramCard({
    required this.layout,
    required this.selected,
    required this.progress,
    required this.hasChildren,
    required this.expanded,
    required this.onToggle,
  });

  final DiagramNodeLayout layout;
  final bool selected;
  final ({int done, int total}) progress;
  final bool hasChildren;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final node = layout.node;

    return Material(
      color: selected ? colors.surface : colors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: selected ? colors.accent : colors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      elevation: 0,
      child: InkWell(
        onTap: () => openNodeDetail(context, ref, node.id),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Layout.s3),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  node.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (progress.total > 0) ...[
                const SizedBox(width: Layout.s2),
                Text(
                  '${progress.done}/${progress.total}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: progress.done > 0 ? colors.accent : colors.muted,
                      ),
                ),
              ],
              if (hasChildren)
                GestureDetector(
                  onTap: onToggle,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.all(Layout.s1),
                    child: Icon(
                      expanded
                          ? Icons.expand_less
                          : Icons.expand_more,
                      size: 18,
                      color: colors.muted,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
