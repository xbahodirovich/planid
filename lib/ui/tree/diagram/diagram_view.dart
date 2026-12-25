import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/database/database.dart';
import '../../../logic/diagram_layout.dart';
import '../../../logic/node_visual.dart';
import '../../../logic/providers.dart';
import '../../../logic/progress.dart';
import '../../detail/detail_panel.dart';
import '../../shared/due_label.dart';
import '../../shared/node_action_bar.dart';
import '../../shared/status_visuals.dart';
import 'diagram_node_drop_target.dart';

/// Pan/zoom canvas: goals branch right, connectors curve between nodes.
class DiagramView extends ConsumerStatefulWidget {
  const DiagramView({super.key, required this.nodes, this.onNodeActivated});

  final List<Node> nodes;
  final void Function(String nodeId)? onNodeActivated;

  @override
  ConsumerState<DiagramView> createState() => _DiagramViewState();
}

class _DiagramViewState extends ConsumerState<DiagramView> {
  final TransformationController _transformation = TransformationController();
  final GlobalKey _viewportKey = GlobalKey();
  bool _fittedOnce = false;
  DiagramOrientation? _fittedOrientation;
  String? _draggingId;
  Offset? _lastDragGlobalPos;
  Timer? _autoPanTimer;
  Size _lastContentSize = Size.zero;
  Size _lastViewportSize = Size.zero;

  @override
  void dispose() {
    _stopAutoPan();
    _transformation.dispose();
    super.dispose();
  }

  void _stopAutoPan() {
    _autoPanTimer?.cancel();
    _autoPanTimer = null;
  }

  Offset _edgePanStep() {
    final pos = _lastDragGlobalPos;
    final box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (pos == null || box == null) return Offset.zero;
    final local = box.globalToLocal(pos);
    final size = box.size;
    const edge = 44.0;
    const maxStep = 14.0;

    double vx = 0;
    if (local.dx < edge) {
      vx = maxStep * ((edge - local.dx) / edge).clamp(0.0, 1.0);
    } else if (local.dx > size.width - edge) {
      vx = -maxStep * ((local.dx - (size.width - edge)) / edge).clamp(0.0, 1.0);
    }

    double vy = 0;
    if (local.dy < edge) {
      vy = maxStep * ((edge - local.dy) / edge).clamp(0.0, 1.0);
    } else if (local.dy > size.height - edge) {
      vy = -maxStep * ((local.dy - (size.height - edge)) / edge).clamp(0.0, 1.0);
    }

    return Offset(vx, vy);
  }

  void _updateAutoPan(DragUpdateDetails details) {
    _lastDragGlobalPos = details.globalPosition;
    final step = _edgePanStep();
    if (step == Offset.zero) {
      _stopAutoPan();
      return;
    }
    _autoPanTimer ??= Timer.periodic(
      const Duration(milliseconds: 24),
      (_) => _tickAutoPan(),
    );
  }

  void _tickAutoPan() {
    if (!mounted || _draggingId == null) {
      _stopAutoPan();
      return;
    }
    final step = _edgePanStep();
    if (step == Offset.zero) {
      _stopAutoPan();
      return;
    }
    final m = _transformation.value.clone();
    final scale = m.getMaxScaleOnAxis();
    final minTx =
        _lastViewportSize.width - (_lastContentSize.width + 400) * scale;
    const maxTx = 400.0;
    final minTy =
        _lastViewportSize.height - (_lastContentSize.height + 400) * scale;
    const maxTy = 400.0;
    m.storage[12] = (m.storage[12] + step.dx)
        .clamp(math.min(minTx, maxTx), math.max(minTx, maxTx));
    m.storage[13] = (m.storage[13] + step.dy)
        .clamp(math.min(minTy, maxTy), math.max(minTy, maxTy));
    _transformation.value = m;
  }

  void _fitToScreen(Size contentSize, Size viewportSize) {
    if (contentSize == Size.zero) return;
    // Reserve room on the right and bottom so the action bar of edge nodes
    // remains visible and tappable without panning.
    const padRight = 96.0;
    const padBottom = 88.0;
    final scale = (viewportSize.width / (contentSize.width + padRight))
        .clamp(0.15, viewportSize.height / (contentSize.height + padBottom))
        .clamp(0.15, 1.0);
    final dx = ((viewportSize.width - (contentSize.width + 48) * scale) / 2)
        .clamp(16.0, double.infinity);
    final dy = ((viewportSize.height - (contentSize.height + 48) * scale) / 2)
        .clamp(16.0, double.infinity);
    _transformation.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final selectedId = ref.watch(selectedNodeIdProvider);
    final orientation = ref.watch(diagramOrientationProvider);
    final layout = computeDiagramLayout(
      widget.nodes,
      ref.watch(treeExpansionProvider),
      orientation: orientation,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        _lastContentSize = layout.size;
        _lastViewportSize = constraints.biggest;
        // Fit when the diagram first appears and again after switching
        // between horizontal and vertical growth.
        if ((!_fittedOnce || _fittedOrientation != orientation) &&
            layout.nodes.isNotEmpty) {
          _fittedOnce = true;
          _fittedOrientation = orientation;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _fitToScreen(layout.size, constraints.biggest);
            }
          });
        }

        return Stack(
          key: _viewportKey,
          children: [
            InteractiveViewer(
              transformationController: _transformation,
              constrained: false,
              panEnabled: _draggingId == null,
              boundaryMargin: const EdgeInsets.all(400),
              minScale: 0.1,
              maxScale: 3,
              child: SizedBox(
                // Extra room right and below so the selected node's action bar
                // stays inside hit-testable bounds even on edge columns/rows.
                width: layout.size.width + 180,
                height: layout.size.height + 64,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      top: 0,
                      width: layout.size.width,
                      height: layout.size.height,
                      child: CustomPaint(
                        size: layout.size,
                        painter: _EdgePainter(
                          edges: layout.edges,
                          orientation: orientation,
                          edgeColors: {
                            for (final item in layout.nodes)
                              item.node.id: statusColor(
                                context,
                                visualKindFor(item.node, widget.nodes),
                              ),
                          },
                          fallbackColor: context.colors.muted,
                          selectedId: selectedId,
                        ),
                      ),
                    ),
                    for (final item in layout.nodes)
                      Positioned(
                        left: item.left,
                        top: item.top,
                        width: DiagramMetrics.nodeWidth,
                        height: DiagramMetrics.nodeHeight,
                        child: DiagramNodeDropTarget(
                          node: item.node,
                          allNodes: widget.nodes,
                          orientation: orientation,
                          hasChildren: _hasChildren(item.node),
                          expanded: !ref
                              .watch(treeExpansionProvider)
                              .contains(item.node.id),
                          onExpandTarget: () => ref
                              .read(treeExpansionProvider.notifier)
                              .expand(item.node.id),
                          onDragStarted: () =>
                              setState(() => _draggingId = item.node.id),
                          onDragUpdate: _updateAutoPan,
                          onDragEnded: () {
                            _stopAutoPan();
                            if (_draggingId != null) {
                              setState(() => _draggingId = null);
                            }
                          },
                          child: _DiagramCard(
                            layout: item,
                            nodes: widget.nodes,
                            selected: item.node.id == selectedId,
                            progress: leafProgress(widget.nodes, item.node.id),
                            hasChildren: _hasChildren(item.node),
                            expanded: !ref
                                .watch(treeExpansionProvider)
                                .contains(item.node.id),
                            onTap: () {
                              if (widget.onNodeActivated != null) {
                                widget.onNodeActivated!(item.node.id);
                              } else {
                                openNodeDetail(context, ref, item.node.id);
                              }
                            },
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
                      ),
                    // Action bar floats above all cards so sibling cards below
                    // never cover or intercept taps on it.
                    if (_draggingId == null)
                      for (final item in layout.nodes)
                        if (item.node.id == selectedId)
                          Positioned(
                            left: item.left,
                            top: item.bottom + 4,
                            child: NodeActionBar(node: item.node, compact: true),
                          ),
                  ],
                ),
              ),
            ),
            // Fit to screen — positioned bottom-left on narrow screens so it
            // stays clear of the shell's bottom-right FAB.
            Positioned(
              left: MediaQuery.sizeOf(context).width < Layout.sidebarBreakpoint
                  ? Layout.s3
                  : null,
              right: MediaQuery.sizeOf(context).width < Layout.sidebarBreakpoint
                  ? null
                  : Layout.s3,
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
    required this.orientation,
    required this.edgeColors,
    required this.fallbackColor,
    required this.selectedId,
  });

  final List<DiagramEdge> edges;
  final DiagramOrientation orientation;
  final Map<String, Color> edgeColors;
  final Color fallbackColor;
  final String? selectedId;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final vertical = orientation == DiagramOrientation.vertical;

    for (final edge in edges) {
      paint.color = edgeColors[edge.toNodeId] ?? fallbackColor;
      paint.strokeWidth = edge.toNodeId == selectedId ? 2.5 : 1.5;
      final path = Path()
        ..moveTo(edge.from.dx, edge.from.dy);
      if (vertical) {
        const mid = DiagramMetrics.verticalBranchGap / 2;
        path.cubicTo(
          edge.from.dx,
          edge.from.dy + mid,
          edge.to.dx,
          edge.to.dy - mid,
          edge.to.dx,
          edge.to.dy,
        );
      } else {
        const mid = DiagramMetrics.horizontalGap / 2;
        path.cubicTo(
          edge.from.dx + mid,
          edge.from.dy,
          edge.to.dx - mid,
          edge.to.dy,
          edge.to.dx,
          edge.to.dy,
        );
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_EdgePainter old) =>
      old.edges != edges ||
      old.orientation != orientation ||
      old.edgeColors != edgeColors ||
      old.fallbackColor != fallbackColor ||
      old.selectedId != selectedId;
}

class _DiagramCard extends StatelessWidget {
  const _DiagramCard({
    required this.layout,
    required this.nodes,
    required this.selected,
    required this.progress,
    required this.hasChildren,
    required this.expanded,
    required this.onTap,
    required this.onToggle,
  });

  final DiagramNodeLayout layout;
  final List<Node> nodes;
  final bool selected;
  final ({int done, int total}) progress;
  final bool hasChildren;
  final bool expanded;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final node = layout.node;
    final kind = visualKindFor(node, nodes);
    final kindColor = statusColor(context, kind);

    return Material(
      color: selected
          ? Color.lerp(colors.surface, colors.text, 0.04)
          : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Layout.radiusCard),
        side: BorderSide(
          color: selected ? colors.text : kindColor,
          width: selected ? 2.0 : 1.5,
        ),
      ),
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Layout.radiusCard),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Layout.s3, Layout.s2, Layout.s2, 0,
              ),
              child: Row(
                children: [
                  StatusGlyph(kind: kind, size: 16),
                  const SizedBox(width: Layout.s2),
                  Expanded(
                    child: Text(
                      node.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (progress.total > 0)
                    Text(
                      '${progress.done}/${progress.total}',
                      style:
                          Theme.of(context).textTheme.labelMedium?.copyWith(
                                color: kindColor,
                              ),
                    )
                  else if (node.dueDate != null)
                    Text(
                      dueLabel(node.dueDate!),
                      style:
                          Theme.of(context).textTheme.labelMedium?.copyWith(
                                color: dueColor(context, node.dueDate!),
                              ),
                    ),
                  if (hasChildren)
                    GestureDetector(
                      onTap: onToggle,
                      behavior: HitTestBehavior.opaque,
                      child: Icon(
                        expanded ? Icons.expand_less : Icons.expand_more,
                        size: 18,
                        color: colors.muted,
                      ),
                    ),
                ],
              ),
            ),
            const Spacer(),
            // Progress bar along the card's bottom edge.
            if (progress.total > 0)
              FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: doneFraction(node, nodes),
                child: Container(
                  height: 3,
                  decoration: BoxDecoration(
                    color: kindColor,
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
              )
            else
              const SizedBox(height: 3),
          ],
        ),
      ),
    );
  }
}
