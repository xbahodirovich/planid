import 'package:flutter/material.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import '../../core/layout.dart';
import '../../core/motion.dart';
import '../../core/theme/app_colors.dart';
import '../../data/database/database.dart';
import '../../data/model/node.dart';
import '../../logic/dates.dart';

/// One row of the tree: chevron, status dot, title, progress, due date.
class TreeNodeTile extends StatelessWidget {
  const TreeNodeTile({
    super.key,
    required this.treeNode,
    required this.selected,
    required this.progress,
    required this.onCycleStatus,
  });

  final TreeViewNode<Node> treeNode;
  final bool selected;
  final ({int done, int total}) progress;
  final VoidCallback onCycleStatus;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final node = treeNode.content;
    final hasChildren = treeNode.children.isNotEmpty;
    final expanded = treeNode.isExpanded;

    return Row(
      children: [
        // Expansion chevron.
        SizedBox.square(
          dimension: 28,
          child: hasChildren
              ? TreeView.wrapChildToToggleNode(
                  node: treeNode,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: AnimatedRotation(
                      turns: expanded ? 0 : -0.25,
                      duration: Motion.of(context, Motion.fast),
                      curve: Motion.curve,
                      child: Icon(
                        Icons.expand_more,
                        size: 20,
                        color: colors.muted,
                      ),
                    ),
                  ),
                )
              : const Padding(
                  padding: EdgeInsets.all(4),
                  child: SizedBox(width: 20, height: 20),
                ),
        ),
        const SizedBox(width: Layout.s2),
        // Status dot — tap cycles todo -> in progress -> done.
        GestureDetector(
          onTap: onCycleStatus,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: _StatusDot(status: node.status, colors: colors),
          ),
        ),
        const SizedBox(width: Layout.s3),
        Expanded(
          child: Text(
            node.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: node.status == NodeStatus.done
                      ? colors.muted
                      : colors.text,
                  decoration: node.status == NodeStatus.done
                      ? TextDecoration.lineThrough
                      : null,
                ),
          ),
        ),
        if (progress.total > 0) ...[
          const SizedBox(width: Layout.s3),
          Text(
            '${progress.done}/${progress.total}',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: progress.done > 0 ? colors.accent : colors.muted,
                ),
          ),
        ],
        if (node.dueDate != null) ...[
          const SizedBox(width: Layout.s3),
          Text(
            _dueLabel(node.dueDate!),
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: _dueColor(context, node.dueDate!, colors),
                ),
          ),
        ],
        const SizedBox(width: Layout.s2),
      ],
    );
  }

  String _dueLabel(DateTime due) {
    final today = dateOnly(DateTime.now());
    final d = dateOnly(due);
    if (isSameDay(d, today)) return 'Today';
    final months = const [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${d.day} ${months[d.month - 1]}';
  }

  Color _dueColor(BuildContext context, DateTime due, AppColors colors) {
    final today = dateOnly(DateTime.now());
    if (isBefore(due, today)) {
      return Theme.of(context).colorScheme.error;
    }
    if (isSameDay(due, today)) return colors.accent;
    return colors.muted;
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.status, required this.colors});

  final NodeStatus status;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final color = status == NodeStatus.todo ? colors.muted : colors.text;
    return Container(
      width: 18,
      height: 18,
      decoration: ShapeDecoration(
        color: status == NodeStatus.done ? color : Colors.transparent,
        shape: CircleBorder(
          side: BorderSide(color: color, width: 1.5),
        ),
      ),
      child: status == NodeStatus.inProgress
          ? Center(
              child: Container(
                width: 6,
                height: 6,
                decoration: ShapeDecoration(color: color, shape: const CircleBorder()),
              ),
            )
          : null,
    );
  }
}
