import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout.dart';
import '../../core/theme/app_colors.dart';
import '../../data/database/database.dart';
import '../../logic/providers.dart';
import '../detail/detail_panel.dart';
import '../shared/create_dialog.dart';
import '../shared/empty_state.dart';
import 'diagram/diagram_view.dart';
import 'tree_list_view.dart';

/// The core screen: a branching diagram on wide screens (pan, zoom,
/// fit-to-screen), with the indented list as the phone view — both support
/// the keyboard moves and share collapse state.
class TreeScreen extends ConsumerStatefulWidget {
  const TreeScreen({super.key});

  @override
  ConsumerState<TreeScreen> createState() => _TreeScreenState();
}

class _TreeScreenState extends ConsumerState<TreeScreen> {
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
          Row(
            children: [
              Text('Tree', style: Theme.of(context).textTheme.headlineSmall),
              const Spacer(),
              const _ViewToggle(),
            ],
          ),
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
              data: (nodes) {
                if (nodes.isEmpty) {
                  return EmptyState(
                    icon: Icons.account_tree_outlined,
                    message: 'No items yet. Plant your first idea.',
                    actionLabel: 'New item',
                    onAction: () => createItemViaDialog(context, ref),
                  );
                }
                return CallbackShortcuts(
                  bindings: _bindings(ref.watch(selectedNodeIdProvider)),
                  child: Focus(
                    focusNode: _treeFocus,
                    autofocus: true,
                    child: _body(nodes),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(List<Node> nodes) {
    final mode = ref.watch(treeViewModeProvider);
    final narrow =
        MediaQuery.sizeOf(context).width < Layout.sidebarBreakpoint;
    final effective =
        mode ?? (narrow ? TreeViewMode.list : TreeViewMode.diagram);

    return Column(
      children: [
        Expanded(
          child: effective == TreeViewMode.diagram
              ? DiagramView(nodes: nodes)
              : TreeListView(
                  nodes: nodes,
                  verticalController: _vertical,
                  onRowActivated: (nodeId) {
                    _treeFocus.requestFocus();
                    openNodeDetail(context, ref, nodeId);
                  },
                ),
        ),
      ],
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
}

/// List ⇄ diagram preference; null = automatic (list on phones).
enum TreeViewMode { list, diagram }

class TreeViewModeNotifier extends Notifier<TreeViewMode?> {
  @override
  TreeViewMode? build() => null;

  void set(TreeViewMode mode) => state = mode;
}

final treeViewModeProvider =
    NotifierProvider<TreeViewModeNotifier, TreeViewMode?>(
  TreeViewModeNotifier.new,
);

class _ViewToggle extends ConsumerWidget {
  const _ViewToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final mode = ref.watch(treeViewModeProvider);
    final narrow =
        MediaQuery.sizeOf(context).width < Layout.sidebarBreakpoint;
    final effective =
        mode ?? (narrow ? TreeViewMode.list : TreeViewMode.diagram);

    return SegmentedButton<TreeViewMode>(
      segments: const [
        ButtonSegment(
          value: TreeViewMode.list,
          icon: Icon(Icons.format_list_bulleted, size: 18),
          tooltip: 'List',
        ),
        ButtonSegment(
          value: TreeViewMode.diagram,
          icon: Icon(Icons.account_tree_outlined, size: 18),
          tooltip: 'Diagram',
        ),
      ],
      selected: {effective},
      showSelectedIcon: false,
      onSelectionChanged: (selection) =>
          ref.read(treeViewModeProvider.notifier).set(selection.first),
      style: ButtonStyle(
        visualDensity: VisualDensity.compact,
        side: WidgetStatePropertyAll(BorderSide(color: colors.border)),
      ),
    );
  }
}
