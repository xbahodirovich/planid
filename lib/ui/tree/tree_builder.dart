import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import '../../data/database/database.dart';
import '../../logic/tree_ops.dart';

/// Builds the [TreeViewNode] tree for the Tree screen.
///
/// Nodes whose parent row has vanished are treated as roots. The builder is
/// cycle-safe: a node already on the current path is skipped.
List<TreeViewNode<Node>> buildTreeViewNodes(
  List<Node> nodes,
  Set<String> collapsedIds,
) {
  final byParent = childrenMap(nodes);
  final knownIds = {for (final n in nodes) n.id};

  TreeViewNode<Node> wrap(Node node, Set<String> path) {
    final childNodes = <TreeViewNode<Node>>[];
    for (final kid in byParent[node.id] ?? const <Node>[]) {
      if (path.contains(kid.id)) continue;
      childNodes.add(wrap(kid, {...path, node.id}));
    }
    return TreeViewNode<Node>(
      node,
      children: childNodes,
      expanded: !collapsedIds.contains(node.id),
    );
  }

  final roots =
      nodes.where((n) => n.parentId == null || !knownIds.contains(n.parentId)).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  return [for (final root in roots) wrap(root, <String>{})];
}
