import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/database.dart';
import '../../logic/providers.dart';

/// Asks for a title and creates a new task, optionally with a due date.
/// Returns the created node, or null when cancelled.
Future<Node?> createItemViaDialog(
  BuildContext context,
  WidgetRef ref, {
  DateTime? dueDate,
}) async {
  final controller = TextEditingController();

  final title = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('New item'),
      content: TextField(
        controller: controller,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'What is it?'),
        onSubmitted: (value) => Navigator.of(context).pop(value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(controller.text),
          child: const Text('Create'),
        ),
      ],
    ),
  );

  final trimmed = title?.trim() ?? '';
  if (trimmed.isEmpty) return null;

  final node = await ref
      .read(nodeRepositoryProvider)
      .create(title: trimmed, dueDate: dueDate);
  ref.read(selectedNodeIdProvider.notifier).select(node.id);

  if (dueDate != null && context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '"${node.title}" is due '
            '${dueDate.day}.${dueDate.month}.',
          ),
        ),
      );
  }
  return node;
}

/// Quiet empty-state helper used across screens until quick capture
/// exists on Today.
void showCreateOrSnack(BuildContext context, WidgetRef ref) {
  createItemViaDialog(context, ref);
}
