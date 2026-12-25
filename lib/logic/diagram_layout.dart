import 'dart:math' as math;
import 'dart:ui';

import '../data/database/database.dart';
import 'tree_ops.dart';

/// Which way the tree grows: branches to the right, or subtasks below.
enum DiagramOrientation { horizontal, vertical }

/// Geometry of the tree diagram.
abstract final class DiagramMetrics {
  static const double nodeWidth = 200;
  static const double nodeHeight = 56;

  /// Horizontal layout: gap between a parent column and its children's.
  static const double horizontalGap = 72;

  /// Horizontal layout: vertical gap between sibling cards.
  static const double verticalGap = 16;

  /// Vertical layout: gap between a parent row and its children's.
  static const double verticalBranchGap = 72;

  /// Vertical layout: horizontal gap between sibling cards.
  static const double horizontalSiblingGap = 16;

  /// Gap between separate root trees (side by side horizontally, stacked
  /// vertically).
  static const double rootGap = 72;
}

/// One visible node in the diagram.
class DiagramNodeLayout {
  const DiagramNodeLayout({
    required this.node,
    required this.offset,
    required this.depth,
    required this.parent,
    required this.indexInParent,
  });

  final Node node;

  /// Top-left corner in diagram coordinates.
  final Offset offset;

  /// Depth: 0 for roots.
  final int depth;

  /// Layout of the parent, null for roots.
  final DiagramNodeLayout? parent;

  /// Position among visible siblings, top to bottom — the work order.
  final int indexInParent;

  double get left => offset.dx;
  double get top => offset.dy;
  double get right => offset.dx + DiagramMetrics.nodeWidth;
  double get bottom => offset.dy + DiagramMetrics.nodeHeight;
  Offset get center => Offset(left + DiagramMetrics.nodeWidth / 2,
      top + DiagramMetrics.nodeHeight / 2);
}

/// A parent-to-child connector, built from the two anchor points.
class DiagramEdge {
  const DiagramEdge({
    required this.from,
    required this.to,
    required this.toNodeId,
  });

  /// Parent anchor: right-center (horizontal) or bottom-center (vertical).
  final Offset from;

  /// Child anchor: left-center (horizontal) or top-center (vertical).
  final Offset to;

  /// Id of the child node the edge points at.
  final String toNodeId;
}

/// Positions of every visible node plus the connectors between them.
///
/// Pure and unit tested: the Tree screen renders whatever this returns.
/// Horizontal: children branch to the right of their parent, stacked in
/// work order. Vertical: subtasks sit in a row below their parent, left to
/// right in work order. Collapsed branches are excluded and treated as
/// leaves.
DiagramLayout computeDiagramLayout(
  List<Node> nodes,
  Set<String> collapsedIds, {
  DiagramOrientation orientation = DiagramOrientation.horizontal,
}) {
  final byParent = childrenMap(nodes);
  final knownIds = {for (final n in nodes) n.id};

  bool isCollapsed(Node node) => collapsedIds.contains(node.id);
  List<Node> visibleChildrenOf(Node node, Set<String> path) {
    if (isCollapsed(node)) return const [];
    return [
      for (final kid in byParent[node.id] ?? const <Node>[])
        if (!path.contains(kid.id)) kid,
    ];
  }

  // Structural pass — ignore collapse here. Roots are nodes without a
  // parent row, with a vanished parent, or promoted cycle members.
  bool hasKnownParent(Node n) =>
      n.parentId != null && knownIds.contains(n.parentId);

  final structuralRoots = nodes
      .where((n) => !hasKnownParent(n))
      .toList()
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

  final reachable = <String>{};
  void markReachable(Node node, Set<String> path) {
    if (path.contains(node.id) || reachable.contains(node.id)) return;
    reachable.add(node.id);
    for (final kid in byParent[node.id] ?? const <Node>[]) {
      markReachable(kid, {...path, node.id});
    }
  }

  for (final root in structuralRoots.toList()) {
    markReachable(root, <String>{});
  }
  // Promote one member of every unreachable component (pure cycles).
  final stranded = nodes
      .where((n) => !reachable.contains(n.id))
      .toList()
    ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  for (final node in stranded) {
    if (reachable.contains(node.id)) continue;
    structuralRoots.add(node);
    markReachable(node, <String>{});
  }

  final layouts = <DiagramNodeLayout>[];

  if (orientation == DiagramOrientation.horizontal) {
    // Subtree heights, memoised. A leaf band is one node tall; a parent's
    // band covers its children's bands plus gaps.
    final heights = <String, double>{};
    double subtreeHeight(Node node, Set<String> path) {
      final cached = heights[node.id];
      if (cached != null) return cached;
      final kids = visibleChildrenOf(node, path);
      final double height;
      if (kids.isEmpty) {
        height = DiagramMetrics.nodeHeight;
      } else {
        var total = 0.0;
        for (var i = 0; i < kids.length; i++) {
          total += subtreeHeight(kids[i], {...path, node.id});
          if (i < kids.length - 1) total += DiagramMetrics.verticalGap;
        }
        height = math.max(DiagramMetrics.nodeHeight, total);
      }
      heights[node.id] = height;
      return height;
    }

    // Subtree widths, memoised — separate root trees sit side by side, so
    // each root's band is as wide as its widest branch.
    final widths = <String, double>{};
    double subtreeWidth(Node node, Set<String> path) {
      final cached = widths[node.id];
      if (cached != null) return cached;
      final kids = visibleChildrenOf(node, path);
      final double width;
      if (kids.isEmpty) {
        width = DiagramMetrics.nodeWidth;
      } else {
        var widest = 0.0;
        for (final kid in kids) {
          widest = math.max(widest, subtreeWidth(kid, {...path, node.id}));
        }
        width = DiagramMetrics.nodeWidth +
            DiagramMetrics.horizontalGap +
            widest;
      }
      widths[node.id] = width;
      return width;
    }

    void place(
      Node node,
      int depth,
      double bandLeft,
      double bandTop,
      DiagramNodeLayout? parent,
      int indexInParent,
      Set<String> path,
    ) {
      final own = DiagramNodeLayout(
        node: node,
        offset: Offset(
          bandLeft +
              depth *
                  (DiagramMetrics.nodeWidth + DiagramMetrics.horizontalGap),
          bandTop +
              (subtreeHeight(node, path) - DiagramMetrics.nodeHeight) / 2,
        ),
        depth: depth,
        parent: parent,
        indexInParent: indexInParent,
      );
      layouts.add(own);

      final kids = visibleChildrenOf(node, path);
      var childTop = bandTop;
      for (var i = 0; i < kids.length; i++) {
        place(kids[i], depth + 1, bandLeft, childTop, own, i,
            {...path, node.id});
        childTop += subtreeHeight(kids[i], {...path, node.id}) +
            DiagramMetrics.verticalGap;
      }
    }

    var left = 0.0;
    for (var i = 0; i < structuralRoots.length; i++) {
      final root = structuralRoots[i];
      place(root, 0, left, 0, null, i, <String>{});
      left += subtreeWidth(root, <String>{}) + DiagramMetrics.rootGap;
    }
  } else {
    // Subtree widths, memoised. A leaf band is one node wide; a parent's
    // band covers its children's bands plus gaps.
    final widths = <String, double>{};
    double subtreeWidth(Node node, Set<String> path) {
      final cached = widths[node.id];
      if (cached != null) return cached;
      final kids = visibleChildrenOf(node, path);
      final double width;
      if (kids.isEmpty) {
        width = DiagramMetrics.nodeWidth;
      } else {
        var total = 0.0;
        for (var i = 0; i < kids.length; i++) {
          total += subtreeWidth(kids[i], {...path, node.id});
          if (i < kids.length - 1) {
            total += DiagramMetrics.horizontalSiblingGap;
          }
        }
        width = math.max(DiagramMetrics.nodeWidth, total);
      }
      widths[node.id] = width;
      return width;
    }

    // Rows occupied by a subtree, memoised — used to stack root trees.
    final rows = <String, int>{};
    int subtreeRows(Node node, Set<String> path) {
      final cached = rows[node.id];
      if (cached != null) return cached;
      var deepest = 0;
      for (final kid in visibleChildrenOf(node, path)) {
        deepest = math.max(deepest, subtreeRows(kid, {...path, node.id}));
      }
      final count = deepest + 1;
      rows[node.id] = count;
      return count;
    }

    void place(
      Node node,
      int depth,
      double bandLeft,
      double bandTop,
      DiagramNodeLayout? parent,
      int indexInParent,
      Set<String> path,
    ) {
      final bandWidth = subtreeWidth(node, path);
      final own = DiagramNodeLayout(
        node: node,
        offset: Offset(
          bandLeft + (bandWidth - DiagramMetrics.nodeWidth) / 2,
          bandTop +
              depth *
                  (DiagramMetrics.nodeHeight +
                      DiagramMetrics.verticalBranchGap),
        ),
        depth: depth,
        parent: parent,
        indexInParent: indexInParent,
      );
      layouts.add(own);

      final kids = visibleChildrenOf(node, path);
      var childLeft = bandLeft;
      for (var i = 0; i < kids.length; i++) {
        final kidWidth = subtreeWidth(kids[i], {...path, node.id});
        place(kids[i], depth + 1, childLeft, bandTop, own, i,
            {...path, node.id});
        childLeft += kidWidth + DiagramMetrics.horizontalSiblingGap;
      }
    }

    var top = 0.0;
    for (var i = 0; i < structuralRoots.length; i++) {
      final root = structuralRoots[i];
      place(root, 0, 0, top, null, i, <String>{});
      final rowCount = subtreeRows(root, <String>{});
      top += rowCount * DiagramMetrics.nodeHeight +
          (rowCount - 1) * DiagramMetrics.verticalBranchGap +
          DiagramMetrics.rootGap;
    }
  }

  final edges = <DiagramEdge>[];
  for (final layout in layouts) {
    final parent = layout.parent;
    if (parent == null) continue;
    edges.add(
      orientation == DiagramOrientation.horizontal
          ? DiagramEdge(
              from: Offset(parent.right, parent.center.dy),
              to: Offset(layout.left, layout.center.dy),
              toNodeId: layout.node.id,
            )
          : DiagramEdge(
              from: Offset(parent.center.dx, parent.bottom),
              to: Offset(layout.center.dx, layout.top),
              toNodeId: layout.node.id,
            ),
    );
  }

  var width = 0.0;
  var height = 0.0;
  for (final layout in layouts) {
    width = math.max(width, layout.right);
    height = math.max(height, layout.bottom);
  }

  return DiagramLayout(
    nodes: layouts,
    edges: edges,
    size: Size(width, height),
    orientation: orientation,
  );
}

/// Positions of every visible node plus the connectors between them.
class DiagramLayout {
  const DiagramLayout({
    required this.nodes,
    required this.edges,
    required this.size,
    this.orientation = DiagramOrientation.horizontal,
  });

  final List<DiagramNodeLayout> nodes;
  final List<DiagramEdge> edges;
  final Size size;
  final DiagramOrientation orientation;
}
