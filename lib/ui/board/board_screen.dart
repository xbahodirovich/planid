import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout.dart';
import '../../core/motion.dart';
import '../../core/theme/app_colors.dart';
import '../../data/database/database.dart';
import '../../data/model/node.dart';
import '../../logic/providers.dart';
import '../shared/create_dialog.dart';
import '../shared/empty_state.dart';
import 'board_column.dart';

/// To do / In progress / Done, leaf items only. Side by side on wide
/// screens; swipeable pages on phones.
class BoardScreen extends ConsumerStatefulWidget {
  const BoardScreen({super.key});

  @override
  ConsumerState<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends ConsumerState<BoardScreen> {
  final PageController _pageController = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final nodesAsync = ref.watch(allNodesProvider);

    return ContentBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Board', style: Theme.of(context).textTheme.headlineSmall),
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
                final leaves = ref.watch(leafNodesProvider);
                if (leaves.isEmpty) {
                  return EmptyState(
                    icon: Icons.view_kanban_outlined,
                    message: 'Nothing on the board yet.',
                    actionLabel: 'New item',
                    onAction: () => createItemViaDialog(context, ref),
                  );
                }
                final columns = _columns(leaves);
                final wide = MediaQuery.sizeOf(context).width >=
                    Layout.sidebarBreakpoint;
                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < columns.length; i++) ...[
                        if (i > 0)
                          const VerticalDivider(width: 1, thickness: 1),
                        Expanded(child: columns[i]),
                      ],
                    ],
                  );
                }
                return _phoneBoard(columns);
              },
            ),
          ),
        ],
      ),
    );
  }

  List<BoardColumn> _columns(List<Node> leaves) {
    final allNodes = ref.watch(allNodesProvider).value ?? const <Node>[];
    final titles = const ['To do', 'In progress', 'Done'];
    return [
      for (final (i, status) in NodeStatus.values.indexed)
        BoardColumn(
          key: ValueKey(status),
          title: titles[i],
          status: status,
          nodes: leaves.where((n) => n.status == status).toList(),
          allNodes: allNodes,
        ),
    ];
  }

  Widget _phoneBoard(List<BoardColumn> columns) {
    final colors = context.colors;
    return Column(
      children: [
        Expanded(
          child: PageView(
            controller: _pageController,
            onPageChanged: (page) => setState(() => _page = page),
            children: [
              for (final column in columns)
                Padding(
                  padding: const EdgeInsets.only(right: Layout.s2),
                  child: column,
                ),
            ],
          ),
        ),
        const SizedBox(height: Layout.s3),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < columns.length; i++)
              Semantics(
                button: true,
                selected: i == _page,
                label: '${columns[i].title} column',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _pageController.animateToPage(
                    i,
                    duration: Motion.of(context, Motion.normal),
                    curve: Motion.curve,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(Layout.s2),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: ShapeDecoration(
                        color: i == _page ? colors.text : colors.border,
                        shape: const CircleBorder(),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: Layout.s2),
      ],
    );
  }
}
