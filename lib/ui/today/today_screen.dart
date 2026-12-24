import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout.dart';
import '../shared/create_dialog.dart';
import '../shared/empty_state.dart';

/// Home screen: overdue, due today, in progress, and Inbox.
/// Populated in step 6 — for now it shows the empty state.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ContentBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Today', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: Layout.s8),
          Expanded(
            child: EmptyState(
              icon: Icons.wb_sunny_outlined,
              message: 'Nothing due today. Enjoy the calm.',
              actionLabel: 'New item',
              onAction: () => createItemViaDialog(context, ref),
            ),
          ),
        ],
      ),
    );
  }
}
