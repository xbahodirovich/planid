import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/database.dart';
import '../../data/model/node.dart';
import '../../logic/providers.dart';

/// Asks for a title and a type, then creates the item — optionally with a
/// due date and/or a parent. Returns the created node, or null when
/// cancelled.
Future<Node?> createItemViaDialog(
  BuildContext context,
  WidgetRef ref, {
  DateTime? dueDate,
  String? parentId,
  NodeType initialType = NodeType.task,
}) async {
  final controller = TextEditingController();
  var type = initialType;

  final result = await showDialog<({String title, NodeType type})>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('New item'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'What is it?'),
              onSubmitted: (value) =>
                  Navigator.of(context).pop((title: value, type: type)),
            ),
            const SizedBox(height: 12),
            SegmentedButton<NodeType>(
              segments: const [
                ButtonSegment(value: NodeType.idea, label: Text('Idea')),
                ButtonSegment(value: NodeType.goal, label: Text('Goal')),
                ButtonSegment(value: NodeType.step, label: Text('Step')),
                ButtonSegment(value: NodeType.task, label: Text('Task')),
              ],
              selected: {type},
              showSelectedIcon: false,
              onSelectionChanged: (selection) =>
                  setState(() => type = selection.first),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(null),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(context).pop((title: controller.text, type: type)),
            child: const Text('Create'),
          ),
        ],
      ),
    ),
  );

  final trimmed = result?.title.trim() ?? '';
  if (trimmed.isEmpty) return null;

  final node = await ref
      .read(nodeRepositoryProvider)
      .create(
        title: trimmed,
        type: result!.type,
        dueDate: dueDate,
        parentId: parentId,
      );
  ref.read(selectedNodeIdProvider.notifier).select(node.id);

  if (dueDate != null && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '"${node.title}" is due ${dueDate.day}.${dueDate.month}.',
          ),
        ),
      );
  }
  return node;
}
