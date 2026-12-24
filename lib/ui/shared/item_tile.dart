import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout.dart';
import '../../core/theme/app_colors.dart';
import '../../data/database/database.dart';
import '../../data/model/node.dart';
import '../../logic/node_visual.dart';
import '../../logic/providers.dart';
import '../detail/detail_panel.dart';
import 'due_label.dart';
import 'status_visuals.dart';

/// Compact item row for list sections: status dot, title, due label.
/// Tapping the dot cycles the status; tapping the row opens the detail.
class ItemTile extends ConsumerWidget {
  const ItemTile({super.key, required this.node, this.subtitle});

  final Node node;
  final String? subtitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final done = node.status == NodeStatus.done;
    final allNodes = ref.watch(allNodesProvider).value ?? const <Node>[];
    final kind = visualKindFor(node, allNodes);

    return Padding(
      padding: const EdgeInsets.only(bottom: Layout.s1),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(Layout.radiusButton),
        child: InkWell(
          onTap: () => openNodeDetail(context, ref, node.id),
          borderRadius: BorderRadius.circular(Layout.radiusButton),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Layout.s2,
              vertical: Layout.s2,
            ),
            child: Row(
              children: [
                StatusGlyph(
                  kind: kind,
                  onTap: () {
                    final next = switch (node.status) {
                      NodeStatus.todo => NodeStatus.inProgress,
                      NodeStatus.inProgress => NodeStatus.done,
                      NodeStatus.done => NodeStatus.todo,
                    };
                    ref
                        .read(nodeRepositoryProvider)
                        .setStatus(node.id, next);
                  },
                ),
                const SizedBox(width: Layout.s2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        node.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            Theme.of(context).textTheme.bodyLarge?.copyWith(
                                  color: done ? colors.muted : colors.text,
                                  decoration: done
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(color: colors.muted),
                        ),
                    ],
                  ),
                ),
                if (node.dueDate != null) ...[
                  const SizedBox(width: Layout.s3),
                  Text(
                    dueLabel(node.dueDate!),
                    style: Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(color: dueColor(context, node.dueDate!)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
