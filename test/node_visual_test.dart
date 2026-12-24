import 'package:flutter_test/flutter_test.dart';

import 'package:planid/data/database/database.dart';
import 'package:planid/data/model/node.dart';
import 'package:planid/logic/node_visual.dart';

Node _node(
  String id, {
  String? parent,
  required int sort,
  NodeStatus status = NodeStatus.todo,
  DateTime? due,
}) {
  final now = DateTime(2026, 1, 1);
  return Node(
    id: id,
    parentId: parent,
    title: id,
    notes: '',
    type: NodeType.task,
    status: status,
    dueDate: due,
    sortOrder: sort,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  final now = DateTime(2026, 3, 10, 12);
  DateTime due(DateTime d) => d;

  test('todo leaf without due date is not started', () {
    expect(
      visualKindFor(_node('a', sort: 0), [_node('a', sort: 0)], now: now),
      NodeVisualKind.notStarted,
    );
  });

  test('in-progress leaf is in progress', () {
    final nodes = [_node('a', sort: 0, status: NodeStatus.inProgress)];
    expect(visualKindFor(nodes.first, nodes, now: now), NodeVisualKind.inProgress);
  });

  test('done leaf is done', () {
    final nodes = [_node('a', sort: 0, status: NodeStatus.done)];
    expect(visualKindFor(nodes.first, nodes, now: now), NodeVisualKind.done);
  });

  test('overdue leaf (past due, not done) is overdue', () {
    final nodes = [
      _node('a', sort: 0, due: due(DateTime(2026, 3, 1))),
    ];
    expect(visualKindFor(nodes.first, nodes, now: now), NodeVisualKind.overdue);
  });

  test('overdue leaf that is done reads as done, not overdue', () {
    final nodes = [
      _node('a', sort: 0, due: due(DateTime(2026, 3, 1)), status: NodeStatus.done),
    ];
    expect(visualKindFor(nodes.first, nodes, now: now), NodeVisualKind.done);
  });

  test('parent with any started leaf is in progress', () {
    final nodes = [
      _node('goal', sort: 0),
      _node('a', parent: 'goal', sort: 0, status: NodeStatus.inProgress),
      _node('b', parent: 'goal', sort: 1),
    ];
    expect(visualKindFor(nodes.first, nodes, now: now), NodeVisualKind.inProgress);
  });

  test('parent with a done leaf (but not all) is in progress', () {
    final nodes = [
      _node('goal', sort: 0),
      _node('a', parent: 'goal', sort: 0, status: NodeStatus.done),
      _node('b', parent: 'goal', sort: 1),
    ];
    expect(visualKindFor(nodes.first, nodes, now: now), NodeVisualKind.inProgress);
  });

  test('parent with all leaves done is done', () {
    final nodes = [
      _node('goal', sort: 0),
      _node('a', parent: 'goal', sort: 0, status: NodeStatus.done),
      _node('b', parent: 'goal', sort: 1, status: NodeStatus.done),
    ];
    expect(visualKindFor(nodes.first, nodes, now: now), NodeVisualKind.done);
  });

  test('parent with an overdue leaf is overdue even when others progress',
      () {
    final nodes = [
      _node('goal', sort: 0),
      _node('a', parent: 'goal', sort: 0, due: due(DateTime(2026, 3, 1))),
      _node('b', parent: 'goal', sort: 1, status: NodeStatus.inProgress),
    ];
    expect(visualKindFor(nodes.first, nodes, now: now), NodeVisualKind.overdue);
  });

  test('overdue counts nest deeply through sub-steps', () {
    final nodes = [
      _node('goal', sort: 0),
      _node('step', parent: 'goal', sort: 0),
      _node('task', parent: 'step', sort: 0, due: due(DateTime(2026, 3, 1))),
    ];
    expect(visualKindFor(nodes.first, nodes, now: now), NodeVisualKind.overdue);
  });

  test('doneFraction is done leaves over all leaves', () {
    final nodes = [
      _node('goal', sort: 0),
      _node('a', parent: 'goal', sort: 0, status: NodeStatus.done),
      _node('b', parent: 'goal', sort: 1),
      _node('c', parent: 'goal', sort: 2, status: NodeStatus.done),
    ];
    expect(doneFraction(nodes.first, nodes), closeTo(2 / 3, 0.001));
    expect(doneFraction(_node('leaf', sort: 0), [_node('leaf', sort: 0)]), 0);
  });
}
