import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/layout.dart';
import '../../core/theme/app_colors.dart';
import '../../logic/providers.dart';
import '../shared/create_dialog.dart';
import '../shared/empty_state.dart';
import '../shared/item_tile.dart';

/// Recent changes: every item, newest change first.
class RecentScreen extends ConsumerWidget {
  const RecentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nodesAsync = ref.watch(allNodesProvider);
    final colors = context.colors;

    return ContentBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Recent', style: Theme.of(context).textTheme.headlineSmall),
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
                final recent = ref.watch(recentProvider);
                if (recent.isEmpty) {
                  return EmptyState(
                    icon: Icons.history,
                    message: 'Changes will show up here.',
                    actionLabel: 'New item',
                    onAction: () => createItemViaDialog(context, ref),
                  );
                }
                final timeFormat = DateFormat('d MMM, HH:mm');
                return ListView(
                  children: [
                    for (final node in recent)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ItemTile(key: ValueKey(node.id), node: node),
                          Padding(
                            padding: const EdgeInsets.only(
                              left: Layout.s6,
                              bottom: Layout.s2,
                            ),
                            child: Text(
                              'changed ${timeFormat.format(node.updatedAt.toLocal())}',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: colors.muted),
                            ),
                          ),
                        ],
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
