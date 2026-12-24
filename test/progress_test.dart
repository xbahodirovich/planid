import 'package:flutter_test/flutter_test.dart';

import 'package:planid/data/database/database.dart';
import 'package:planid/data/model/node.dart';
import 'package:planid/logic/progress.dart';

Node _node(
  String id, {
  String? parent,
  required int sort,
  NodeStatus status = NodeStatus.todo,
}) {
  final now = DateTime(2026, 1, 1);
  return Node(
    id: id,
    parentId: parent,
    title: id,
    notes: '',
    type: NodeType.task,
    status: status,
    dueDate: null,
    sortOrder: sort,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  test('counts done leaves out of all leaves across nested levels', () {
    final nodes = [
      _node('goal', sort: 0),
      _node('a', parent: 'goal', sort: 0, status: NodeStatus.done),
      _node('b', parent: 'goal', sort: 1, status: NodeStatus.inProgress),
      _node('b1', parent: 'b', sort: 0, status: NodeStatus.done),
      _node('b2', parent: 'b', sort: 1),
    ];
    final progress = leafProgress(nodes, 'goal');
    expect(progress.total, 3); // a, b1, b2 — b is not a leaf
    expect(progress.done, 2); // a, b1
  });

  test('node without children has no progress to show', () {
    final nodes = [_node('solo', sort: 0)];
    final progress = leafProgress(nodes, 'solo');
    expect(progress.total, 0);
    expect(progress.done, 0);
  });

  test('deeper nesting still reaches every leaf exactly once', () {
    final nodes = [
      _node('root', sort: 0),
      _node('g1', parent: 'root', sort: 0),
      _node('g2', parent: 'root', sort: 1),
      _node('x', parent: 'g1', sort: 0),
      _node('y', parent: 'x', sort: 0, status: NodeStatus.done),
      _node('z', parent: 'g2', sort: 0),
    ];
    final progress = leafProgress(nodes, 'root');
    expect(progress.total, 2); // y, z
    expect(progress.done, 1); // y
  });

  test('in-progress and todo leaves never count as done', () {
    final nodes = [
      _node('goal', sort: 0),
      _node('a', parent: 'goal', sort: 0, status: NodeStatus.inProgress),
      _node('b', parent: 'goal', sort: 1),
    ];
    final progress = leafProgress(nodes, 'goal');
    expect(progress.done, 0);
    expect(progress.total, 2);
  });

  test('all leaves done reads as complete', () {
    final nodes = [
      _node('goal', sort: 0),
      _node('a', parent: 'goal', sort: 0, status: NodeStatus.done),
      _node('b', parent: 'goal', sort: 1, status: NodeStatus.done),
    ];
    final progress = leafProgress(nodes, 'goal');
    expect(progress.done, progress.total);
  });
}
