import 'package:flutter_test/flutter_test.dart';

import 'package:planid/data/database/database.dart';
import 'package:planid/data/model/node.dart';
import 'package:planid/logic/diagram_layout.dart';
import 'package:planid/logic/tree_ops.dart';

Node _node(String id, {String? parent, required int sort}) {
  final now = DateTime(2026, 1, 1);
  return Node(
    id: id,
    parentId: parent,
    title: id,
    notes: '',
    type: NodeType.task,
    status: NodeStatus.todo,
    dueDate: null,
    sortOrder: sort,
    createdAt: now,
    updatedAt: now,
  );
}

/// goal -> a, b -> (b1 -> b1a), c
final _tree = [
  _node('goal', sort: 0),
  _node('a', parent: 'goal', sort: 0),
  _node('b', parent: 'goal', sort: 1),
  _node('b1', parent: 'b', sort: 0),
  _node('b1a', parent: 'b1', sort: 0),
  _node('c', parent: 'goal', sort: 2),
];

void main() {
  test('a single node sits at the origin with no edges', () {
    final layout = computeDiagramLayout([_node('solo', sort: 0)], {});
    expect(layout.nodes, hasLength(1));
    expect(layout.nodes.single.offset, const Offset(0, 0));
    expect(layout.edges, isEmpty);
    expect(layout.size.width, DiagramMetrics.nodeWidth);
    expect(layout.size.height, DiagramMetrics.nodeHeight);
  });

  test('children branch right of the parent, stacked in work order', () {
    final layout = computeDiagramLayout(_tree, {});
    final byId = {for (final n in layout.nodes) n.node.id: n};

    expect(byId['a']!.depth, 1);
    expect(byId['b']!.depth, 1);
    expect(byId['c']!.depth, 1);
    // Work order: a above b above c.
    expect(byId['a']!.top, lessThan(byId['b']!.top));
    expect(byId['b']!.top, lessThan(byId['c']!.top));
    // All on the same column.
    expect(byId['a']!.left, byId['b']!.left);
    // Parent vertically centered between its children.
    final goal = byId['goal']!;
    final mid = (byId['a']!.center.dy + byId['c']!.center.dy) / 2;
    expect(goal.center.dy, closeTo(mid, 0.01));
  });

  test('every visible non-root node has an incoming edge', () {
    final layout = computeDiagramLayout(_tree, {});
    expect(layout.edges, hasLength(5)); // a, b, b1, b1a, c
    for (final edge in layout.edges) {
      expect(edge.from.dx, lessThan(edge.to.dx));
      // Child's left edge sits exactly one gap right of the parent's right.
      expect(edge.to.dx - edge.from.dx, DiagramMetrics.horizontalGap);
    }
  });

  test('deep chain steps right by column width', () {
    final layout = computeDiagramLayout(_tree, {});
    final byId = {for (final n in layout.nodes) n.node.id: n};
    final step =
        DiagramMetrics.nodeWidth + DiagramMetrics.horizontalGap;
    expect(byId['b1']!.left - byId['b']!.left, step);
    expect(byId['b1a']!.left - byId['b1']!.left, step);
  });

  test('collapsed branches are pruned and count as leaf bands', () {
    final full = computeDiagramLayout(_tree, {});
    final collapsed = computeDiagramLayout(_tree, {'b'});

    expect(
      collapsed.nodes.map((n) => n.node.id),
      everyElement(isNot('b1a')),
    );
    expect(collapsed.nodes.length, full.nodes.length - 2); // b1 and b1a gone
    // b now occupies a single-node band: no children below it on its column.
    final byId = {for (final n in collapsed.nodes) n.node.id: n};
    expect(byId['c']!.top - byId['b']!.top, DiagramMetrics.nodeHeight + DiagramMetrics.verticalGap);
  });

  test('collapsing the root prunes the whole branch', () {
    final collapsed = computeDiagramLayout(_tree, {'goal'});
    expect(collapsed.nodes.map((n) => n.node.id), ['goal']);
    expect(collapsed.edges, isEmpty);
  });

  test('orphans are treated as roots', () {
    final nodes = [
      _node('lost-child', parent: 'ghost', sort: 0),
      _node('root', sort: 1),
    ];
    final layout = computeDiagramLayout(nodes, {});
    expect(layout.nodes.length, 2);
    expect(layout.nodes.every((n) => n.depth == 0), isTrue);
  });

  test('layout tolerates cycles instead of looping forever', () {
    final cyclic = [
      _node('x', parent: 'y', sort: 0),
      _node('y', parent: 'x', sort: 1),
    ];
    final layout = computeDiagramLayout(cyclic, {});
    expect(layout.nodes, hasLength(2));
  });

  test('sibling order follows sortOrder, not list order', () {
    final nodes = [
      _node('goal', sort: 0),
      _node('late', parent: 'goal', sort: 5),
      _node('early', parent: 'goal', sort: 1),
    ];
    final layout = computeDiagramLayout(nodes, {});
    final yEarly = layout.nodes.firstWhere((n) => n.node.id == 'early').top;
    final yLate = layout.nodes.firstWhere((n) => n.node.id == 'late').top;
    expect(yEarly, lessThan(yLate));
  });

  test('indexInParent reflects the work order', () {
    final layout = computeDiagramLayout(_tree, {});
    final byId = {for (final n in layout.nodes) n.node.id: n};
    expect(byId['a']!.indexInParent, 0);
    expect(byId['b']!.indexInParent, 1);
    expect(byId['c']!.indexInParent, 2);
    expect(siblingsOf(_tree, 'goal').length, 3);
  });

  test('horizontal separate roots sit side by side, not stacked', () {
    final nodes = [
      _node('one', sort: 0),
      _node('one-kid', parent: 'one', sort: 0),
      _node('two', sort: 1),
    ];
    final layout = computeDiagramLayout(nodes, {});
    final byId = {for (final n in layout.nodes) n.node.id: n};
    // Second root starts to the right of the first tree, aligned to the top.
    expect(byId['two']!.top, 0);
    expect(byId['one-kid']!.top, 0);
    expect(
      byId['two']!.left,
      byId['one-kid']!.right + DiagramMetrics.rootGap,
    );
  });

  test('vertical layout puts children in a row below the parent', () {
    final layout = computeDiagramLayout(
      _tree,
      {},
      orientation: DiagramOrientation.vertical,
    );
    final byId = {for (final n in layout.nodes) n.node.id: n};

    expect(layout.orientation, DiagramOrientation.vertical);
    expect(byId['goal']!.top, 0);
    final rowTop =
        DiagramMetrics.nodeHeight + DiagramMetrics.verticalBranchGap;
    expect(byId['a']!.top, rowTop);
    expect(byId['b']!.top, rowTop);
    expect(byId['c']!.top, rowTop);
    // Work order left to right.
    expect(byId['a']!.left, lessThan(byId['b']!.left));
    expect(byId['b']!.left, lessThan(byId['c']!.left));
    // Parent horizontally centered over its children's span.
    final spanMid = (byId['a']!.left + byId['c']!.right) / 2;
    expect(byId['goal']!.center.dx, closeTo(spanMid, 0.01));

    // Every connector drops straight down by the branch gap.
    expect(layout.edges, hasLength(5));
    for (final edge in layout.edges) {
      expect(edge.from.dy, lessThan(edge.to.dy));
      expect(edge.to.dy - edge.from.dy, DiagramMetrics.verticalBranchGap);
    }
  });

  test('vertical deep chain steps down a row and aligns centers', () {
    final layout = computeDiagramLayout(
      _tree,
      {},
      orientation: DiagramOrientation.vertical,
    );
    final byId = {for (final n in layout.nodes) n.node.id: n};
    final step = DiagramMetrics.nodeHeight + DiagramMetrics.verticalBranchGap;
    expect(byId['b1']!.top - byId['b']!.top, step);
    expect(byId['b1a']!.top - byId['b1']!.top, step);
    // Single children sit directly under their parent.
    expect(byId['b1']!.center.dx, closeTo(byId['b']!.center.dx, 0.01));
    expect(byId['b1a']!.center.dx, closeTo(byId['b1']!.center.dx, 0.01));
  });

  test('vertical collapsed branches are pruned and close the row gap', () {
    final collapsed = computeDiagramLayout(
      _tree,
      {'b'},
      orientation: DiagramOrientation.vertical,
    );
    final byId = {for (final n in collapsed.nodes) n.node.id: n};
    expect(byId.keys, containsAll(['goal', 'a', 'b', 'c']));
    expect(byId.keys, isNot(contains('b1a')));
    expect(
      byId['c']!.left - byId['b']!.left,
      DiagramMetrics.nodeWidth + DiagramMetrics.horizontalSiblingGap,
    );
  });

  test('vertical separate roots sit side by side', () {
    final nodes = [
      _node('one', sort: 0),
      _node('one-kid', parent: 'one', sort: 0),
      _node('two', sort: 1),
    ];
    final layout = computeDiagramLayout(
      nodes,
      {},
      orientation: DiagramOrientation.vertical,
    );
    final byId = {for (final n in layout.nodes) n.node.id: n};
    // Both root trees start at the top row.
    expect(byId['one']!.top, 0);
    expect(byId['two']!.top, 0);
    // One's child sits below it; Two sits to the right of One's band.
    expect(byId['one-kid']!.top, greaterThan(byId['one']!.top));
    expect(
      byId['two']!.left,
      byId['one-kid']!.right + DiagramMetrics.rootGap,
    );
  });
}
