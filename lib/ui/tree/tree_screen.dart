import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import '../../core/layout.dart';
import '../../core/theme/app_colors.dart';
import '../../data/database/database.dart';
import '../../data/model/node.dart';
import '../../logic/providers.dart';
import '../../logic/progress.dart';
import '../detail/detail_panel.dart';
import '../shared/empty_state.dart';
import '../shared/feedback.dart';
import 'node_drop_target.dart';
import 'tree_builder.dart';
import 'tree_node_tile.dart';

/// Collapsible indented list of every item. Enter adds a sibling,
/// Tab / Shift+Tab indent and outdent — only while the tree has focus.
class TreeScreen extends ConsumerStatefulWidget {
  const TreeScreen({super.key});

  @override
  ConsumerState<TreeScreen> createState() => _TreeScreenState();
}

class _TreeScreenState extends ConsumerState<TreeScreen> {
  final TreeViewController _controller = TreeViewController();
  final ScrollController _vertical = ScrollController();
  final FocusNode _treeFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Autofocus alone is not enough: the shell's Focus node already owns
    // primary focus, and key events only bubble upward — never down into
    // this screen's shortcuts.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _treeFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _vertical.dispose();
    _treeFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nodesAsync = ref.watch(allNodesProvider);
    ref.watch(selectedNodeIdProvider);

    return ContentBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tree', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: Layout.s6),
          Expanded(
            child: nodesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Text(
                  'Something went wrong while loading your items.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              data: (nodes) => nodes.isEmpty
                  ? EmptyState(
                      icon: Icons.account_tree_outlined,
                      message: 'No items yet. Plant your first idea.',
                      actionLabel: 'New item',
                      onAction: () => showComingSoonSnack(context, 'Quick add'),
                    )
                  : _buildTree(nodes),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTree(List<Node> nodes) {
    final colors = context.colors;
    final selectedId = ref.watch(selectedNodeIdProvider);
    final treeNodes = buildTreeViewNodes(
      nodes,
      ref.watch(treeExpansionProvider),
    );

    return CallbackShortcuts(
      bindings: _bindings(selectedId),
      child: Focus(
        focusNode: _treeFocus,
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // The viewport gives rows unbounded width (horizontal scroll
            // axis); size each tile explicitly so the title can flex.
            final treeWidth = constraints.maxWidth;
            return Scrollbar(
              controller: _vertical,
              child: TreeView<Node>(
                controller: _controller,
                tree: treeNodes,
                verticalDetails:
                    ScrollableDetails.vertical(controller: _vertical),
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
                        (recognizer) => recognizer.onTap = () {
                          _treeFocus.requestFocus();
                          openNodeDetail(context, ref, node.id);
                        },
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
                        allNodes: nodes,
                        onExpandTarget: () => _controller.toggleNode(treeNode),
                        child: TreeNodeTile(
                          treeNode: treeNode,
                          selected: node.id == selectedId,
                          progress: leafProgress(nodes, node.id),
                          onCycleStatus: () => _cycleStatus(node),
                        ),
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  Map<ShortcutActivator, VoidCallback> _bindings(String? selectedId) {
    return {
      SingleActivator(LogicalKeyboardKey.enter): () async {
        if (selectedId == null) {
          final node =
              await ref.read(nodeRepositoryProvider).create(title: 'New item');
          ref.read(selectedNodeIdProvider.notifier).select(node.id);
          return;
        }
        final node = await ref
            .read(nodeRepositoryProvider)
            .createSiblingAfter(selectedId);
        ref.read(selectedNodeIdProvider.notifier).select(node.id);
      },
      SingleActivator(LogicalKeyboardKey.tab): () {
        if (selectedId != null) {
          ref.read(nodeRepositoryProvider).indent(selectedId);
        }
      },
      SingleActivator(LogicalKeyboardKey.tab, shift: true): () {
        if (selectedId != null) {
          ref.read(nodeRepositoryProvider).outdent(selectedId);
        }
      },
    };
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
