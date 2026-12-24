import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import '../../core/layout.dart';
import '../../core/theme/app_colors.dart';
import '../../data/database/database.dart';
import '../../logic/providers.dart';
import '../../logic/tree_ops.dart';

/// Where a dragged node lands relative to the target row.
enum _DropZone { before, child, after }

/// Wraps a tree row so other rows can be dropped onto it:
/// upper/lower edge = reorder among the target's siblings,
/// middle = re-parent as the target's child.
///
/// Uses [Draggable] with a mouse and [LongPressDraggable] on touch so
/// vertical scrolling keeps working on phones.
class NodeDropTarget extends ConsumerStatefulWidget {
  const NodeDropTarget({
    super.key,
    required this.treeNode,
    required this.allNodes,
    required this.onExpandTarget,
    required this.child,
  });

  final TreeViewNode<Node> treeNode;
  final List<Node> allNodes;
  final VoidCallback onExpandTarget;
  final Widget child;

  @override
  ConsumerState<NodeDropTarget> createState() => _NodeDropTargetState();
}

class _NodeDropTargetState extends ConsumerState<NodeDropTarget> {
  _DropZone? _zone;
  Timer? _expandTimer;

  static bool get _usesMouse {
    return const {TargetPlatform.macOS, TargetPlatform.windows, TargetPlatform.linux}
        .contains(defaultTargetPlatform);
  }

  @override
  void dispose() {
    _expandTimer?.cancel();
    super.dispose();
  }

  void _updateZone(DragTargetDetails<Node> details) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(details.offset);
    final h = box.size.height;
    final zone = local.dy < h * 0.3
        ? _DropZone.before
        : local.dy > h * 0.7
            ? _DropZone.after
            : _DropZone.child;

    if (zone != _zone) {
      setState(() => _zone = zone);
      _expandTimer?.cancel();
      final target = widget.treeNode;
      if (zone == _DropZone.child &&
          target.children.isNotEmpty &&
          !target.isExpanded) {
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

    final target = widget.treeNode.content;
    final repo = ref.read(nodeRepositoryProvider);
    final allNodes = widget.allNodes;

    try {
      switch (zone) {
        case _DropZone.child:
          final children = siblingsOf(allNodes, target.id);
          await repo.moveNode(
            dragged.id,
            newParentId: target.id,
            index: children.length,
          );
        case _DropZone.before || _DropZone.after:
          final siblings = siblingsOf(allNodes, target.parentId);
          await repo.moveNode(
            dragged.id,
            newParentId: target.parentId,
            index: dropIndex(
              siblings,
              dragged.id,
              target.id,
              before: zone == _DropZone.before,
            ),
          );
      }
    } on ArgumentError {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text("Can't move an item into its own sub-items."),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final node = widget.treeNode.content;

    Widget draggable(Widget child) {
      final feedback = Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Layout.radiusButton),
          side: BorderSide(color: colors.accent),
        ),
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            node.title,
            maxLines: 1,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
      if (_usesMouse) {
        return Draggable<Node>(
          data: node,
          feedback: feedback,
          childWhenDragging: Opacity(opacity: 0.4, child: child),
          child: child,
        );
      }
      return LongPressDraggable<Node>(
        data: node,
        feedback: feedback,
        // Pointer anchor keeps DragTargetDetails.offset at the finger, so
        // the drop-zone math matches what the user sees.
        dragAnchorStrategy: pointerDragAnchorStrategy,
        childWhenDragging: Opacity(opacity: 0.4, child: child),
        child: child,
      );
    }

    return DragTarget<Node>(
      onWillAcceptWithDetails: (details) => details.data.id != node.id,
      onMove: _updateZone,
      onLeave: (_) => _cancelZone(),
      onAcceptWithDetails: (details) => _performMove(details.data),
      builder: (context, candidates, rejected) {
        final dropping = candidates.isNotEmpty;
        final child = DecoratedBox(
          decoration: ShapeDecoration(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Layout.radiusButton),
              side: _zone == _DropZone.child
                  ? BorderSide(color: colors.accent, width: 1.5)
                  : BorderSide.none,
            ),
          ),
          child: draggable(widget.child),
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dropping && _zone == _DropZone.before)
              _DropLine(color: colors.accent),
            child,
            if (dropping && _zone == _DropZone.after)
              _DropLine(color: colors.accent),
          ],
        );
      },
    );
  }
}

class _DropLine extends StatelessWidget {
  const _DropLine({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 2,
      margin: const EdgeInsets.symmetric(vertical: 1),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(1),
      ),
    );
  }
}
