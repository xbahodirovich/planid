import '../data/database/database.dart';

/// Pure tree operations over a flat node list. Unit tested; the repository
/// re-enforces the guards before writing.

/// Siblings of [parentId] (null = roots), ordered by sortOrder.
List<Node> siblingsOf(List<Node> nodes, String? parentId) {
  final siblings =
      nodes.where((n) => n.parentId == parentId).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  return siblings;
}

/// parent id -> children, sorted by sortOrder.
Map<String?, List<Node>> childrenMap(List<Node> nodes) {
  final map = <String?, List<Node>>{};
  for (final n in nodes) {
    map.putIfAbsent(n.parentId, () => []).add(n);
  }
  for (final kids in map.values) {
    kids.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }
  return map;
}

/// True when [nodeId] may be moved under [newParentId].
///
/// Never allowed into itself or into one of its own descendants.
bool canMoveTo(List<Node> nodes, String nodeId, String? newParentId) {
  if (newParentId == null) return true;
  if (newParentId == nodeId) return false;
  final byId = {for (final n in nodes) n.id: n};
  String? cursor = newParentId;
  while (cursor != null) {
    if (cursor == nodeId) return false;
    cursor = byId[cursor]?.parentId;
  }
  return true;
}

/// New sibling id order after moving [movedId] to [index].
///
/// Works both when [movedId] is already among [siblings] (reorder) and when
/// it is joining from another parent (re-parent).
List<String> reorderIds(List<Node> siblings, String movedId, int index) {
  final ids = siblings.map((n) => n.id).toList()..remove(movedId);
  final clamped = index.clamp(0, ids.length);
  ids.insert(clamped, movedId);
  return ids;
}

/// All strict descendants of [id] (excluding the node itself), depth-first.
List<Node> descendantsFrom(List<Node> nodes, String id) {
  final byParent = childrenMap(nodes);
  final result = <Node>[];
  final stack = [...(byParent[id] ?? const <Node>[])];
  while (stack.isNotEmpty) {
    final node = stack.removeLast();
    result.add(node);
    stack.addAll(byParent[node.id] ?? const <Node>[]);
  }
  return result;
}

/// Drop index for moving [draggedId] just before/after [targetId] among
/// [siblings]. Accounts for the dragged node leaving its current slot, so
/// 'before target' stays a no-op when it is already directly above.
int dropIndex(
  List<Node> siblings,
  String draggedId,
  String targetId, {
  required bool before,
}) {
  final without = siblings.where((n) => n.id != draggedId).toList();
  final targetIndex = without.indexWhere((n) => n.id == targetId);
  if (targetIndex == -1) return without.length;
  return before ? targetIndex : targetIndex + 1;
}

/// Index of [id] among its siblings, or -1 when unknown.
int indexOf(List<Node> nodes, String id) {
  final node = nodes.where((n) => n.id == id).firstOrNull;
  if (node == null) return -1;
  return siblingsOf(nodes, node.parentId).indexWhere((n) => n.id == id);
}
