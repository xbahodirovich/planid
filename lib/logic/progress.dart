import '../data/database/database.dart';
import '../data/model/node.dart';
import 'tree_ops.dart';

/// Progress of a parent: done leaf descendants / all leaf descendants.
///
/// The node itself is not counted. Returns (0, 0) when it has no
/// descendants — there is nothing to show then.
({int done, int total}) leafProgress(List<Node> nodes, String id) {
  final byParent = childrenMap(nodes);
  var done = 0;
  var total = 0;
  final stack = [...(byParent[id] ?? const <Node>[])];
  while (stack.isNotEmpty) {
    final node = stack.removeLast();
    final kids = byParent[node.id];
    if (kids == null || kids.isEmpty) {
      total++;
      if (node.status == NodeStatus.done) done++;
    } else {
      stack.addAll(kids);
    }
  }
  return (done: done, total: total);
}
