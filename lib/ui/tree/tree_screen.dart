import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout.dart';
import '../../core/theme/app_colors.dart';
import '../../data/database/database.dart';
import '../../logic/diagram_layout.dart';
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
    final mode = ref.watch(treeViewModeProvider);
    final narrow =
        MediaQuery.sizeOf(context).width < Layout.sidebarBreakpoint;
    final effective = mode ?? (narrow ? TreeViewMode.list : TreeViewMode.diagram);

    return ContentBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Tree', style: Theme.of(context).textTheme.headlineSmall),
              const Spacer(),
              if (effective == TreeViewMode.diagram) ...[
                const _OrientationToggle(),
                const SizedBox(width: Layout.s2),
              ],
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
                return Focus(
                  focusNode: _treeFocus,
                  autofocus: true,
                  onKeyEvent: _handleKeyEvent,
                  child: _body(nodes, effective),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(List<Node> nodes, TreeViewMode effective) {
    return Column(
      children: [
        Expanded(
          child: effective == TreeViewMode.diagram
              ? DiagramView(
                  nodes: nodes,
                  onNodeActivated: (nodeId) {
                    _treeFocus.requestFocus();
                    openNodeDetail(context, ref, nodeId);
                  },
                )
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

  bool _isEditingText() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorStateOfType<EditableTextState>() != null;
  }

  KeyEventResult _handleKeyEvent(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (!_treeFocus.hasFocus || _isEditingText()) return KeyEventResult.ignored;

    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }

    final selectedId = ref.read(selectedNodeIdProvider);
    if (event.logicalKey == LogicalKeyboardKey.enter && !keyboard.isShiftPressed) {
      () async {
        final repo = ref.read(nodeRepositoryProvider);
        final node = selectedId == null
            ? await repo.create(title: 'New item')
            : await repo.createSiblingAfter(selectedId);
        ref.read(selectedNodeIdProvider.notifier).select(node.id);
      }();
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.tab) {
      if (selectedId != null) {
        final repo = ref.read(nodeRepositoryProvider);
        if (keyboard.isShiftPressed) {
          repo.outdent(selectedId);
        } else {
          repo.indent(selectedId);
        }
      }
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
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

/// Switches diagram growth between branches right and subtasks below.
class _OrientationToggle extends ConsumerWidget {
  const _OrientationToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vertical =
        ref.watch(diagramOrientationProvider) == DiagramOrientation.vertical;
    return IconButton.outlined(
      tooltip: vertical ? 'Show branches to the right' : 'Show subtasks below',
      onPressed: () => ref.read(diagramOrientationProvider.notifier).toggle(),
      icon: Icon(vertical ? Icons.swap_horiz : Icons.swap_vert, size: 18),
      color: context.colors.text,
      visualDensity: VisualDensity.compact,
    );
  }
}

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
