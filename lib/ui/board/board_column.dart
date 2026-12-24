import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout.dart';
import '../../core/theme/app_colors.dart';
import '../../data/database/database.dart';
import '../../data/model/node.dart';
import '../../logic/node_visual.dart';
import '../../logic/providers.dart';
import '../detail/detail_panel.dart';
import '../shared/adaptive_draggable.dart';
import '../shared/due_label.dart';
import '../shared/status_visuals.dart';

/// One board column: header, leaf cards, drop target for [status].
class BoardColumn extends ConsumerWidget {
  const BoardColumn({
    super.key,
    required this.title,
    required this.status,
    required this.nodes,
    required this.allNodes,
  });

  final String title;
  final NodeStatus status;
  final List<Node> nodes;
  final List<Node> allNodes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;

    return DragTarget<Node>(
      onWillAcceptWithDetails: (details) => details.data.status != status,
      onAcceptWithDetails: (details) =>
          ref.read(nodeRepositoryProvider).setStatus(details.data.id, status),
      builder: (context, candidates, _) {
        final hovered = candidates.isNotEmpty;
        return Container(
          decoration: ShapeDecoration(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Layout.radiusCard),
              side: BorderSide(
                color: hovered ? colors.accent : Colors.transparent,
                width: 1.5,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Layout.s3, Layout.s3, Layout.s3, Layout.s2,
                ),
                child: Row(
                  children: [
                    Text(
                      title,
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(color: colors.text),
                    ),
                    const SizedBox(width: Layout.s2),
                    Text(
                      '${nodes.length}',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: nodes.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(Layout.s3),
                        child: Text(
                          'No items',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(
                          Layout.s2, 0, Layout.s2, Layout.s4,
                        ),
                        itemCount: nodes.length,
                        itemBuilder: (context, index) {
                          final node = nodes[index];
                          return _BoardCard(
                            key: ValueKey(node.id),
                            node: node,
                            allNodes: allNodes,
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BoardCard extends ConsumerWidget {
  const _BoardCard({super.key, required this.node, required this.allNodes});

  final Node node;
  final List<Node> allNodes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final parentMatches =
        allNodes.where((n) => n.id == node.parentId).toList();
    final parent = parentMatches.isEmpty ? null : parentMatches.single;
    final kind = visualKindFor(node, allNodes);
    final done = node.status == NodeStatus.done;

    final card = Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Layout.radiusCard),
        side: BorderSide(
          color: kind == NodeVisualKind.overdue ? colors.deepRed : colors.border,
        ),
      ),
      elevation: 0,
      child: InkWell(
        onTap: () => openNodeDetail(context, ref, node.id),
        borderRadius: BorderRadius.circular(Layout.radiusCard),
        child: Padding(
          padding: const EdgeInsets.all(Layout.s3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: StatusGlyph(kind: kind, size: 16),
                  ),
                  const SizedBox(width: Layout.s2),
                  Expanded(
                    child: Text(
                      node.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: done ? colors.muted : colors.text,
                            decoration:
                                done ? TextDecoration.lineThrough : null,
                          ),
                    ),
                  ),
                ],
              ),
              if (parent != null || node.dueDate != null) ...[
                const SizedBox(height: Layout.s2),
                Row(
                  children: [
                    if (parent != null)
                      Expanded(
                        child: Text(
                          'in ${parent.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      )
                    else
                      const Spacer(),
                    if (node.dueDate != null) ...[
                      if (parent != null) const SizedBox(width: Layout.s2),
                      Text(
                        dueLabel(node.dueDate!),
                        style: Theme.of(context)
                            .textTheme
                            .labelMedium
                            ?.copyWith(
                              color: dueColor(context, node.dueDate!),
                            ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: Layout.s2),
      child: AdaptiveDraggable<Node>(
        data: node,
        feedback: Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Layout.radiusCard),
            side: BorderSide(color: colors.accent),
          ),
          elevation: 0,
          child: Padding(
            padding: const EdgeInsets.all(Layout.s3),
            child: Text(node.title, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.4, child: card),
        child: card,
      ),
    );
  }
}
