import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout.dart';
import '../../core/theme/app_colors.dart';
import '../../data/database/database.dart';
import '../../data/model/node.dart';
import '../../logic/providers.dart';
import '../detail/detail_panel.dart';
import 'delete_flow.dart';

enum _NodeTypeChoice { idea, goal, step, task }

/// Buttons for the selected node: add child, siblings, insert step,
/// split, type menu, delete.
class NodeActionBar extends ConsumerWidget {
  const NodeActionBar({super.key, required this.node, this.compact = false});

  final Node node;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final repo = ref.read(nodeRepositoryProvider);

    Future<void> focusCreated(String id) async {
      ref.read(pendingTitleFocusIdProvider.notifier).request(id);
      final insideSheet =
          context.findAncestorWidgetOfExactType<NodeDetail>()?.inSheet ?? false;
      final narrow =
          MediaQuery.sizeOf(context).width < Layout.sidebarBreakpoint;
      if (narrow && !insideSheet) {
        await openNodeDetail(context, ref, id);
      } else {
        ref.read(selectedNodeIdProvider.notifier).select(id);
      }
    }

    Future<void> addChild() async {
      ref.read(treeExpansionProvider.notifier).expand(node.id);
      final created = await repo.create(
        title: 'New item',
        parentId: node.id,
      );
      await focusCreated(created.id);
    }

    Future<void> addSibling(bool after) async {
      final created = after
          ? await repo.createSiblingAfter(node.id)
          : await repo.createSiblingBefore(node.id);
      await focusCreated(created.id);
    }

    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: colors.border),
      ),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Wrap(
          spacing: 0,
          children: [
            _Action(
              tooltip: 'Add child',
              icon: Icons.subdirectory_arrow_right,
              compact: compact,
              onTap: addChild,
            ),
            _Action(
              tooltip: 'Add task above',
              icon: Icons.playlist_add,
              compact: compact,
              onTap: () => addSibling(false),
            ),
            _Action(
              tooltip: 'Add task below',
              icon: Icons.playlist_add,
              // Mirror the icon so above/below read differently.
              rotation: 180,
              compact: compact,
              onTap: () => addSibling(true),
            ),
            if (node.parentId != null)
              _Action(
                tooltip: 'Insert step between parent and this item',
                icon: Icons.call_split,
                compact: compact,
                onTap: () async {
                  try {
                    final step = await repo.insertBetween(
                      parentId: node.parentId!,
                      childId: node.id,
                    );
                    await focusCreated(step.id);
                  } on ArgumentError {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                          content: Text('Only works on a direct child.'),
                        ),
                      );
                  }
                },
              ),
            _Action(
              tooltip: 'Split into subtasks',
              icon: Icons.splitscreen,
              compact: compact,
              onTap: () => _split(context, ref),
            ),
            PopupMenuButton<_NodeTypeChoice>(
              tooltip: 'Change type',
              onSelected: (choice) => repo.updateFields(
                node.id,
                type: switch (choice) {
                  _NodeTypeChoice.idea => NodeType.idea,
                  _NodeTypeChoice.goal => NodeType.goal,
                  _NodeTypeChoice.step => NodeType.step,
                  _NodeTypeChoice.task => NodeType.task,
                },
              ),
              itemBuilder: (context) => const [
                PopupMenuItem(value: _NodeTypeChoice.idea, child: Text('Idea')),
                PopupMenuItem(value: _NodeTypeChoice.goal, child: Text('Goal')),
                PopupMenuItem(value: _NodeTypeChoice.step, child: Text('Step')),
                PopupMenuItem(value: _NodeTypeChoice.task, child: Text('Task')),
              ],
              child: Padding(
                padding: EdgeInsets.all(compact ? 4 : 8),
                child: Icon(
                  Icons.label_outline,
                  size: compact ? 16 : 18,
                  color: colors.muted,
                ),
              ),
            ),
            _Action(
              tooltip: 'Delete',
              icon: Icons.delete_outline,
              compact: compact,
              error: true,
              onTap: () => confirmAndDelete(context, ref, node),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _split(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final lines = await showDialog<List<String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Split into subtasks'),
        content: SizedBox(
          width: 320,
          child: TextField(
            controller: controller,
            autofocus: true,
            minLines: 4,
            maxLines: 8,
            decoration: const InputDecoration(hintText: 'One task per line'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(context).pop(controller.text.split('\n')),
            child: const Text('Split'),
          ),
        ],
      ),
    );
    if (lines == null) return;
    final created = await ref
        .read(nodeRepositoryProvider)
        .splitIntoSubtasks(node.id, lines);
    if (created.isNotEmpty && context.mounted) {
      ref.read(treeExpansionProvider.notifier).expand(node.id);
      ref.read(selectedNodeIdProvider.notifier).select(created.first.id);
    }
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.compact = false,
    this.rotation = 0,
    this.error = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;
  final bool compact;
  final double rotation;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      padding: compact ? const EdgeInsets.all(4) : null,
      constraints: compact
          ? const BoxConstraints(minWidth: 32, minHeight: 32)
          : null,
      icon: Transform.rotate(
        angle: rotation * 3.14159265 / 180,
        child: Icon(
          icon,
          size: compact ? 16 : 18,
          color: error ? Theme.of(context).colorScheme.error : colors.muted,
        ),
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}
