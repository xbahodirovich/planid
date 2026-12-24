import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import '../../core/layout.dart';
import '../../core/theme/app_colors.dart';
import '../../data/database/database.dart';
import '../../data/model/node.dart';
import '../../logic/providers.dart';
import '../../logic/node_visual.dart';
import '../../logic/progress.dart';
import 'node_drop_target.dart';
import 'tree_builder.dart';
import 'tree_node_tile.dart';

/// The indented list view. Primary on phones, second view on desktop.
class TreeListView extends ConsumerStatefulWidget {
  const TreeListView({
    super.key,
    required this.nodes,
    required this.verticalController,
    required this.onRowActivated,
  });

  final List<Node> nodes;
  final ScrollController verticalController;

  /// Called with the node id when a row is activated; the screen keeps
  /// keyboard focus on the tree and opens the detail.
  final void Function(String nodeId) onRowActivated;

  @override
  ConsumerState<TreeListView> createState() => _TreeListViewState();
}

class _TreeListViewState extends ConsumerState<TreeListView> {
  final TreeViewController _controller = TreeViewController();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final selectedId = ref.watch(selectedNodeIdProvider);
    final treeNodes = buildTreeViewNodes(
      widget.nodes,
      ref.watch(treeExpansionProvider),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // The viewport gives rows unbounded width (horizontal scroll
        // axis); size each tile explicitly so the title can flex.
        final treeWidth = constraints.maxWidth;
        return Scrollbar(
          controller: widget.verticalController,
          child: TreeView<Node>(
            controller: _controller,
            tree: treeNodes,
            verticalDetails:
                ScrollableDetails.vertical(controller: widget.verticalController),
            indentation: TreeViewIndentationType.custom(24),
            onNodeToggle: (treeNode) {
              final notifier = ref.read(treeExpansionProvider.notifier);
              treeNode.isExpanded
                  ? notifier.expand(treeNode.content.id)
                  : notifier.collapse(treeNode.content.id);
            },
            treeRowBuilder: (treeNode) {
              final node = treeNode.content;
              return TreeRow(
                extent: const FixedTreeRowExtent(44),
                backgroundDecoration: node.id == selectedId
                    ? SpanDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(8),
                      )
                    : null,
                recognizerFactories: <Type, GestureRecognizerFactory>{
                  TapGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                    () => TapGestureRecognizer(),
                    (recognizer) => recognizer.onTap = () =>
                        widget.onRowActivated(node.id),
                  ),
                },
              );
            },
            treeNodeBuilder: (context, treeNode, animationStyle) {
              final node = treeNode.content;
              final indent = (treeNode.depth ?? 0) * 24.0;
              final tileWidth =
                  (treeWidth - indent - Layout.s3).clamp(120.0, double.infinity);
              return Padding(
                padding: const EdgeInsets.only(right: Layout.s3),
                child: SizedBox(
                  width: tileWidth,
                  height: 44,
                  child: NodeDropTarget(
                    treeNode: treeNode,
                    allNodes: widget.nodes,
                    onExpandTarget: () => _controller.toggleNode(treeNode),
                    child: TreeNodeTile(
                      treeNode: treeNode,
                      selected: node.id == selectedId,
                      progress: leafProgress(widget.nodes, node.id),
                      kind: visualKindFor(node, widget.nodes),
                      onCycleStatus: () => _cycleStatus(node),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _cycleStatus(Node node) {
    final next = switch (node.status) {
      NodeStatus.todo => NodeStatus.inProgress,
      NodeStatus.inProgress => NodeStatus.done,
      NodeStatus.done => NodeStatus.todo,
    };
    ref.read(nodeRepositoryProvider).setStatus(node.id, next);
  }
}
