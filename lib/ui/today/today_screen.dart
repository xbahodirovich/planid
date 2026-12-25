import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout.dart';
import '../../core/theme/app_colors.dart';
import '../../data/database/database.dart';
import '../../logic/providers.dart';
import '../shared/empty_state.dart';
import '../shared/item_tile.dart';

/// Home screen: quick capture, then Overdue, Due today, In progress and
/// Inbox. Quick capture creates a root task with no due date — it lands in
/// Inbox.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  final _captureController = TextEditingController();
  final _captureFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    // Cmd+N (and the shell's new-item action) bumps the tick; focusing the
    // quick-capture field is Today's response.
    ref.listenManual(quickCaptureFocusTickProvider, (_, _) {
      if (mounted) _captureFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _captureController.dispose();
    _captureFocus.dispose();
    super.dispose();
  }

  void _capture() {
    final title = _captureController.text.trim();
    if (title.isEmpty) return;
    ref.read(nodeRepositoryProvider).create(title: title);
    _captureController.clear();
    _captureFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final nodesAsync = ref.watch(allNodesProvider);
    final colors = context.colors;

    return ContentBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Today', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: Layout.s6),
          TextField(
            controller: _captureController,
            focusNode: _captureFocus,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _capture(),
            decoration: InputDecoration(
              hintText: 'Add an item…',
              suffixIcon: IconButton(
                tooltip: 'Add item',
                onPressed: _capture,
                icon: const Icon(Icons.add, size: 20),
              ),
            ),
          ),
          const SizedBox(height: Layout.s5),
          Expanded(
            child: nodesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Text(
                  'Something went wrong while loading your items.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              data: (nodes) => _sections(nodes, colors),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sections(List<Node> nodes, AppColors colors) {
    final overdue = ref.watch(overdueProvider);
    final dueToday = ref.watch(dueTodayProvider);
    final inProgress = ref.watch(inProgressProvider);
    final inbox = ref.watch(inboxProvider);

    final sections = <(String, List<Node>)>[
      ('Overdue', overdue),
      ('Due today', dueToday),
      ('In progress', inProgress),
      ('Inbox', inbox),
    ];
    final visible =
        sections.where((section) => section.$2.isNotEmpty).toList();

    if (visible.isEmpty) {
      return EmptyState(
        icon: Icons.wb_sunny_outlined,
        message: 'Nothing due today. Enjoy the calm.',
        actionLabel: 'Add an item',
        onAction: () => _captureFocus.requestFocus(),
      );
    }

    return ListView(
      children: [
        for (final (title, items) in visible) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: Layout.s2),
            child: Row(
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: title == 'Overdue'
                            ? Theme.of(context).colorScheme.error
                            : null,
                      ),
                ),
                const SizedBox(width: Layout.s2),
                Text(
                  '${items.length}',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: Layout.s2,
              vertical: Layout.s2,
            ),
            margin: const EdgeInsets.only(bottom: Layout.s6),
            decoration: ShapeDecoration(
              color: colors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Layout.radiusCard),
                side: BorderSide(color: colors.border),
              ),
            ),
            child: Column(
              children: [
                for (final node in items) ItemTile(key: ValueKey(node.id), node: node),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
