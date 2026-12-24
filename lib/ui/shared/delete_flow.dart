import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database/database.dart';
import '../../logic/providers.dart';
import '../../logic/tree_ops.dart';

/// Asks for confirmation, deletes the node with its descendants, and offers
/// Undo in a snackbar.
Future<void> confirmAndDelete(
  BuildContext context,
  WidgetRef ref,
  Node node,
) async {
  final nodes = ref.read(allNodesProvider).value ?? const <Node>[];
  final subCount = descendantsFrom(nodes, node.id).length;
  final message = subCount == 0
      ? 'You can undo right after.'
      : '$subCount sub-${subCount == 1 ? 'item goes' : 'items go'} with it. '
          'You can undo right after.';

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Delete "${node.title}"?'),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed != true) return;

  // Capture app-scoped objects before any await: the widget that called us
  // (e.g. a bottom sheet) may unmount while the snackbar is still showing.
  final repo = ref.read(nodeRepositoryProvider);
  final undoNotifier = ref.read(undoProvider.notifier);
  final selectedNotifier = ref.read(selectedNodeIdProvider.notifier);

  final removed = await repo.deleteWithDescendants(node.id);
  undoNotifier.stash(removed);
  selectedNotifier.select(null);

  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('Deleted "${node.title}"'),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await repo.restore(removed);
            undoNotifier.clear();
          },
        ),
      ),
    );
}
