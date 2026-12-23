import 'package:flutter/material.dart';

import '../../core/layout.dart';
import '../shared/empty_state.dart';
import '../shared/feedback.dart';

/// To do / In progress / Done columns. Built in step 4 — for now it shows
/// the empty state.
class BoardScreen extends StatelessWidget {
  const BoardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ContentBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Board', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: Layout.s8),
          Expanded(
            child: EmptyState(
              icon: Icons.view_kanban_outlined,
              message: 'Nothing on the board yet.',
              actionLabel: 'New item',
              onAction: () => showComingSoonSnack(context, 'Quick add'),
            ),
          ),
        ],
      ),
    );
  }
}
