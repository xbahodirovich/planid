import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/layout.dart';
import '../../core/theme/app_colors.dart';
import '../../data/database/database.dart';
import '../../data/model/node.dart';
import '../../data/repositories/node_repository.dart';
import '../../logic/providers.dart';
import '../shared/delete_flow.dart';
import '../shared/node_action_bar.dart';

/// Opens the detail for a node: selecting is enough on wide screens (the
/// side panel shows it); narrow screens get a bottom sheet.
Future<void> openNodeDetail(
  BuildContext context,
  WidgetRef ref,
  String nodeId,
) async {
  ref.read(selectedNodeIdProvider.notifier).select(nodeId);
  if (MediaQuery.sizeOf(context).width < Layout.sidebarBreakpoint) {
    await _showDetailSheet(context, nodeId);
  }
}

Future<void> _showDetailSheet(BuildContext context, String nodeId) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: _DetailSheetContent(initialNodeId: nodeId),
      ),
    ),
  );
}

class _DetailSheetContent extends ConsumerWidget {
  const _DetailSheetContent({required this.initialNodeId});

  final String initialNodeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedId = ref.watch(selectedNodeIdProvider);
    final targetId = selectedId ?? initialNodeId;
    return NodeDetail(
      key: ValueKey(targetId),
      nodeId: targetId,
      inSheet: true,
    );
  }
}

/// Side panel shown next to the content on wide screens.
class DetailPanel extends ConsumerWidget {
  const DetailPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedId = ref.watch(selectedNodeIdProvider);
    final nodesAsync = ref.watch(allNodesProvider);
    final colors = context.colors;

    Widget body = _Hint(
      icon: Icons.sticky_note_2_outlined,
      message: 'Select an item to see its details.',
    );

    if (selectedId != null) {
      final nodes = nodesAsync.value ?? const <Node>[];
      final matches = nodes.where((n) => n.id == selectedId).toList();
      if (matches.isNotEmpty) {
        body = NodeDetail(key: ValueKey(selectedId), nodeId: selectedId);
      }
    }

    return Container(
      width: 360,
      color: colors.background,
      child: body,
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 28, color: colors.muted.withValues(alpha: 0.7)),
          const SizedBox(height: Layout.s3),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: colors.muted),
          ),
        ],
      ),
    );
  }
}

/// The shared detail form: title, type, status, due date, notes, delete.
/// Text edits save automatically after a short pause.
class NodeDetail extends ConsumerStatefulWidget {
  const NodeDetail({
    super.key,
    required this.nodeId,
    this.inSheet = false,
  });

  final String nodeId;
  final bool inSheet;

  @override
  ConsumerState<NodeDetail> createState() => _NodeDetailState();
}

class _NodeDetailState extends ConsumerState<NodeDetail> {
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();
  final _titleFocus = FocusNode();
  final _notesFocus = FocusNode();
  Timer? _saveTimer;
  String? _loadedId;
  Node? _currentNode;
  late final NodeRepository _repo;

  @override
  void initState() {
    super.initState();
    // Captured early so the final save can run safely from dispose().
    _repo = ref.read(nodeRepositoryProvider);
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _flushSave();
    _titleController.dispose();
    _notesController.dispose();
    _titleFocus.dispose();
    _notesFocus.dispose();
    super.dispose();
  }

  void _syncControllers(Node node) {
    _currentNode = node;
    if (_loadedId != node.id) {
      _loadedId = node.id;
      _titleController.text = node.title;
      _notesController.text = node.notes;
      return;
    }
    // Follow external changes, but never fight the user's cursor.
    if (!_titleFocus.hasFocus && _titleController.text != node.title) {
      _titleController.text = node.title;
    }
    if (!_notesFocus.hasFocus && _notesController.text != node.notes) {
      _notesController.text = node.notes;
    }
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), _flushSave);
  }

  void _flushSave() {
    final node = _currentNode;
    if (node == null) return;

    final title = _titleController.text.trim();
    if (title.isNotEmpty && title != node.title) {
      _repo.updateFields(node.id, title: title);
    }
    if (_notesController.text != node.notes) {
      _repo.updateFields(node.id, notes: _notesController.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nodesAsync = ref.watch(allNodesProvider);
    final nodes = nodesAsync.value ?? const <Node>[];
    final matches = nodes.where((n) => n.id == widget.nodeId).toList();

    if (matches.isEmpty) {
      // The node was deleted elsewhere; close this sheet if it is open.
      // removeRoute targets THIS route — a plain pop() would pop whatever
      // route is currently on top (e.g. the delete dialog while it is
      // animating out).
      if (widget.inSheet) {
        final route = ModalRoute.of(context);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && route != null && route.isActive) {
            Navigator.of(context).removeRoute(route);
          }
        });
      }
      return const SizedBox.shrink();
    }

    final node = matches.single;
    _syncControllers(node);
    final pendingFocusId = ref.watch(pendingTitleFocusIdProvider);
    if (pendingFocusId == widget.nodeId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(pendingTitleFocusIdProvider.notifier).clear(widget.nodeId);
        _titleFocus.requestFocus();
        _titleController.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _titleController.text.length,
        );
      });
    }
    final colors = context.colors;

    final form = ListView(
      padding: const EdgeInsets.all(Layout.s6),
      children: [
        NodeActionBar(node: node),
        const SizedBox(height: Layout.s4),
        TextField(
          controller: _titleController,
          focusNode: _titleFocus,
          style: Theme.of(context).textTheme.titleMedium,
          decoration: InputDecoration(
            hintText: 'Title',
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: EdgeInsets.zero,
          ),
          onChanged: (_) => _scheduleSave(),
          onSubmitted: (_) => _flushSave(),
        ),
        const SizedBox(height: Layout.s4),
        SegmentedButton<NodeType>(
          segments: const [
            ButtonSegment(value: NodeType.idea, label: Text('Idea')),
            ButtonSegment(value: NodeType.goal, label: Text('Goal')),
            ButtonSegment(value: NodeType.step, label: Text('Step')),
            ButtonSegment(value: NodeType.task, label: Text('Task')),
          ],
          selected: {node.type},
          showSelectedIcon: false,
          onSelectionChanged: (selection) => ref
              .read(nodeRepositoryProvider)
              .updateFields(node.id, type: selection.first),
        ),
        const SizedBox(height: Layout.s4),
        SegmentedButton<NodeStatus>(
          segments: const [
            ButtonSegment(value: NodeStatus.todo, label: Text('To do')),
            ButtonSegment(
              value: NodeStatus.inProgress,
              label: Text('In progress'),
            ),
            ButtonSegment(value: NodeStatus.done, label: Text('Done')),
          ],
          selected: {node.status},
          showSelectedIcon: false,
          onSelectionChanged: (selection) => ref
              .read(nodeRepositoryProvider)
              .updateFields(node.id, status: selection.first),
        ),
        const SizedBox(height: Layout.s5),
        _DueRow(node: node),
        const SizedBox(height: Layout.s5),
        TextField(
          controller: _notesController,
          focusNode: _notesFocus,
          maxLines: 5,
          minLines: 3,
          decoration: InputDecoration(hintText: 'Notes'),
          onChanged: (_) => _scheduleSave(),
        ),
        const SizedBox(height: Layout.s6),
        OutlinedButton.icon(
          onPressed: () => confirmAndDelete(context, ref, node),
          icon: const Icon(Icons.delete_outline, size: 18),
          label: const Text('Delete'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
            side: BorderSide(
              color: Theme.of(context).colorScheme.error.withValues(alpha: 0.4),
            ),
          ),
        ),
        const SizedBox(height: Layout.s3),
        Text(
          'Created ${DateFormat('d MMM y').format(node.createdAt)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );

    if (!widget.inSheet) {
      return form;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const SizedBox(width: 48),
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: Layout.s3),
              decoration: BoxDecoration(
                color: colors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close, size: 20),
            ),
          ],
        ),
        Flexible(child: form),
      ],
    );
  }
}

class _DueRow extends ConsumerWidget {
  const _DueRow({required this.node});

  final Node node;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = node.dueDate;

    return Row(
      children: [
        Text('Due', style: Theme.of(context).textTheme.labelMedium),
        const Spacer(),
        if (due != null)
          Text(
            DateFormat('d MMM y').format(due),
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        IconButton(
          tooltip: 'Pick a date',
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: due ?? DateTime.now(),
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );
            if (picked != null) {
              ref
                  .read(nodeRepositoryProvider)
                  .updateFields(node.id, dueDate: DateTime(picked.year, picked.month, picked.day));
            }
          },
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        if (due != null)
          IconButton(
            tooltip: 'Clear due date',
            onPressed: () => ref
                .read(nodeRepositoryProvider)
                .updateFields(node.id, clearDueDate: true),
            icon: const Icon(Icons.close, size: 18),
          ),
      ],
    );
  }
}
