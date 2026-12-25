import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/layout.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/database/database.dart';
import '../../../logic/diagram_layout.dart';
import '../../../logic/providers.dart';
import '../../../logic/tree_ops.dart';
import '../../shared/adaptive_draggable.dart';

/// Where a dragged card lands relative to the target card.
enum _DiagramDropZone { before, child, after }

/// Wraps a diagram card so it can be dragged to move and receive other
/// cards dropped before, after, or onto it (as a child).
///
/// Uses [Draggable] with a mouse and [LongPressDraggable] on touch so
/// normal canvas panning continues to work on empty space and touch.
class DiagramNodeDropTarget extends ConsumerStatefulWidget {
  const DiagramNodeDropTarget({
    super.key,
    required this.node,
    required this.allNodes,
    required this.orientation,
    required this.hasChildren,
    required this.expanded,
    required this.onExpandTarget,
    required this.onDragStarted,
    required this.onDragUpdate,
    required this.onDragEnded,
    required this.child,
  });

  final Node node;
  final List<Node> allNodes;
  final DiagramOrientation orientation;
  final bool hasChildren;
  final bool expanded;
  final VoidCallback onExpandTarget;
  final VoidCallback onDragStarted;
  final ValueChanged<DragUpdateDetails> onDragUpdate;
  final VoidCallback onDragEnded;
  final Widget child;

  @override
  ConsumerState<DiagramNodeDropTarget> createState() =>
      _DiagramNodeDropTargetState();
}

class _DiagramNodeDropTargetState extends ConsumerState<DiagramNodeDropTarget> {
  _DiagramDropZone? _zone;
  Timer? _expandTimer;

  @override
  void dispose() {
    _expandTimer?.cancel();
    super.dispose();
  }

  void _updateZone(DragTargetDetails<Node> details) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(details.offset);
    // Siblings stack vertically in horizontal growth, so before/after split
    // the card top/bottom; side by side in vertical growth, so they split
    // the card left/right.
    final horizontal =
        widget.orientation == DiagramOrientation.horizontal;
    final along = horizontal ? local.dy : local.dx;
    final extent = horizontal ? box.size.height : box.size.width;
    final zone = along < extent * 0.28
        ? _DiagramDropZone.before
        : along > extent * 0.72
            ? _DiagramDropZone.after
            : _DiagramDropZone.child;

    if (zone != _zone) {
      setState(() => _zone = zone);
      _expandTimer?.cancel();
      if (zone == _DiagramDropZone.child &&
          widget.hasChildren &&
          !widget.expanded) {
        _expandTimer = Timer(const Duration(milliseconds: 600), () {
          if (mounted) widget.onExpandTarget();
        });
      }
    }
  }

  void _cancelZone() {
    _expandTimer?.cancel();
    if (_zone != null) setState(() => _zone = null);
  }

  Future<void> _performMove(Node dragged) async {
    final zone = _zone;
    _cancelZone();
    if (zone == null) return;

    final target = widget.node;
    final allNodes = widget.allNodes;
    final oldParentId = dragged.parentId;
    final oldIndex = indexOf(allNodes, dragged.id);

    final String? newParentId;
    final int targetIndex;
    switch (zone) {
      case _DiagramDropZone.child:
        newParentId = target.id;
        targetIndex = siblingsOf(allNodes, target.id)
            .where((n) => n.id != dragged.id)
            .length;
      case _DiagramDropZone.before || _DiagramDropZone.after:
        newParentId = target.parentId;
        final siblings = siblingsOf(allNodes, target.parentId);
        targetIndex = dropIndex(
          siblings,
          dragged.id,
          target.id,
          before: zone == _DiagramDropZone.before,
        );
    }

    if (newParentId == oldParentId && targetIndex == oldIndex) return;

    final repo = ref.read(nodeRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    if (zone == _DiagramDropZone.child) {
      ref.read(treeExpansionProvider.notifier).expand(target.id);
    }

    try {
      await repo.moveNode(
        dragged.id,
        newParentId: newParentId,
        index: targetIndex,
      );
    } on ArgumentError {
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text("Can't move an item into its own sub-items."),
          ),
        );
      return;
    }

    if (!mounted) return;
    final restoreIndex = oldIndex < 0 ? 0 : oldIndex;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Moved "${dragged.title}"'),
          duration: const Duration(seconds: 6),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => repo.moveNode(
              dragged.id,
              newParentId: oldParentId,
              index: restoreIndex,
            ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final node = widget.node;
    final vertical =
        widget.orientation == DiagramOrientation.vertical;

    final feedback = Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Layout.radiusCard),
        side: BorderSide(color: colors.accent, width: 1.5),
      ),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Layout.s3,
          vertical: Layout.s2,
        ),
        child: Text(
          node.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    );

    final draggable = AdaptiveDraggable<Node>(
      data: node,
      feedback: feedback,
      onDragStarted: widget.onDragStarted,
      onDragUpdate: widget.onDragUpdate,
      onDragEnd: (_) => widget.onDragEnded(),
      onDraggableCanceled: (_, _) => widget.onDragEnded(),
      childWhenDragging: Opacity(opacity: 0.35, child: widget.child),
      child: widget.child,
    );

    return DragTarget<Node>(
      onWillAcceptWithDetails: (details) =>
          details.data.id != node.id &&
          canMoveTo(widget.allNodes, details.data.id, node.id),
      onMove: _updateZone,
      onLeave: (_) => _cancelZone(),
      onAcceptWithDetails: (details) => _performMove(details.data),
      builder: (context, candidates, rejected) {
        final dropping = candidates.isNotEmpty;
        final invalid = rejected.any((d) => d.id != node.id);

        return Stack(
          clipBehavior: Clip.none,
          children: [
            draggable,
            if (dropping && _zone == _DiagramDropZone.child)
              Positioned.fill(
                child: IgnorePointer(
                  child: _ZoneOverlay(
                    color: colors.accent,
                    icon: Icons.subdirectory_arrow_right,
                    iconRotation: vertical ? 90 : 0,
                  ),
                ),
              ),
            if (invalid)
              Positioned.fill(
                child: IgnorePointer(
                  child: _ZoneOverlay(
                    color: colors.deepRed,
                    icon: Icons.block,
                  ),
                ),
              ),
            if (dropping && _zone == _DiagramDropZone.before)
              vertical
                  ? Positioned(
                      top: 0,
                      bottom: 0,
                      left: -6,
                      child: IgnorePointer(
                        child: _DropBar(color: colors.accent, vertical: true),
                      ),
                    )
                  : Positioned(
                      left: 0,
                      right: 0,
                      top: -6,
                      child: IgnorePointer(
                        child: _DropBar(color: colors.accent),
                      ),
                    ),
            if (dropping && _zone == _DiagramDropZone.after)
              vertical
                  ? Positioned(
                      top: 0,
                      bottom: 0,
                      right: -6,
                      child: IgnorePointer(
                        child: _DropBar(color: colors.accent, vertical: true),
                      ),
                    )
                  : Positioned(
                      left: 0,
                      right: 0,
                      bottom: -6,
                      child: IgnorePointer(
                        child: _DropBar(color: colors.accent),
                      ),
                    ),
          ],
        );
      },
    );
  }
}

class _ZoneOverlay extends StatelessWidget {
  const _ZoneOverlay({
    required this.color,
    required this.icon,
    this.iconRotation = 0,
  });

  final Color color;
  final IconData icon;
  final double iconRotation;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(Layout.radiusCard),
        border: Border.all(color: color, width: 2),
      ),
      child: Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Transform.rotate(
            angle: iconRotation * 3.14159265 / 180,
            child: Icon(icon, size: 15, color: color),
          ),
        ),
      ),
    );
  }
}

class _DropBar extends StatelessWidget {
  const _DropBar({required this.color, this.vertical = false});

  final Color color;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final dot = Container(
      width: 7,
      height: 7,
      decoration: ShapeDecoration(color: color, shape: const CircleBorder()),
    );
    if (vertical) {
      return SizedBox(
        width: 8,
        child: Column(
          children: [
            dot,
            Expanded(
              child: Center(child: Container(width: 2.5, color: color)),
            ),
            dot,
          ],
        ),
      );
    }
    return SizedBox(
      height: 8,
      child: Row(
        children: [
          dot,
          Expanded(child: Container(height: 2.5, color: color)),
          dot,
        ],
      ),
    );
  }
}
