import '../data/database/database.dart';
import '../data/model/node.dart';
import 'dates.dart';
import 'progress.dart';
import 'tree_ops.dart';

/// How a node reads at a glance: color and icon derive from this.
enum NodeVisualKind { notStarted, inProgress, done, overdue }

/// Leaves: from their own status and due date. Parents: derived from
/// their leaves — all leaves done means done, any overdue leaf means
/// overdue, any leaf started or done means in progress.
NodeVisualKind visualKindFor(
  Node node,
  List<Node> nodes, {
  DateTime? now,
}) {
  final current = now ?? DateTime.now();
  final kids = (childrenMap(nodes)[node.id] ?? const <Node>[]);
  if (kids.isEmpty) {
    return _leafKind(node, current);
  }

  var doneLeaves = 0;
  var totalLeaves = 0;
  var anyStarted = false;
  var anyOverdue = false;

  final stack = [...kids];
  while (stack.isNotEmpty) {
    final n = stack.removeLast();
    final nested = (childrenMap(nodes)[n.id] ?? const <Node>[]);
    if (nested.isEmpty) {
      totalLeaves++;
      switch (_leafKind(n, current)) {
        case NodeVisualKind.done:
          doneLeaves++;
          anyStarted = true;
        case NodeVisualKind.inProgress:
          anyStarted = true;
        case NodeVisualKind.overdue:
          anyOverdue = true;
        case NodeVisualKind.notStarted:
          break;
      }
    } else {
      stack.addAll(nested);
    }
  }

  if (totalLeaves > 0 && doneLeaves == totalLeaves) {
    return NodeVisualKind.done;
  }
  if (anyOverdue) return NodeVisualKind.overdue;
  if (anyStarted) return NodeVisualKind.inProgress;
  return NodeVisualKind.notStarted;
}

NodeVisualKind _leafKind(Node node, DateTime now) {
  if (node.status == NodeStatus.done) return NodeVisualKind.done;
  if (node.dueDate != null && isBefore(node.dueDate!, now)) {
    return NodeVisualKind.overdue;
  }
  if (node.status == NodeStatus.inProgress) return NodeVisualKind.inProgress;
  return NodeVisualKind.notStarted;
}

/// 0..1 fraction of done leaves; 0 when there is nothing to show.
double doneFraction(Node node, List<Node> nodes) {
  final progress = leafProgress(nodes, node.id);
  if (progress.total == 0) return 0;
  return progress.done / progress.total;
}
