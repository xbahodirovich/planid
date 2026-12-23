import 'package:flutter/material.dart';

import '../../core/layout.dart';
import '../shared/empty_state.dart';
import '../shared/feedback.dart';

/// Collapsible indented list of all items. Built in step 3 — for now it
/// shows the empty state.
class TreeScreen extends StatelessWidget {
  const TreeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ContentBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tree', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: Layout.s8),
          Expanded(
            child: EmptyState(
              icon: Icons.account_tree_outlined,
              message: 'No items yet. Plant your first idea.',
              actionLabel: 'New item',
              onAction: () => showComingSoonSnack(context, 'Quick add'),
            ),
          ),
        ],
      ),
    );
  }
}
