import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../logic/tree_ops.dart';
import '../database/database.dart';
import '../model/node.dart';

/// Domain operations on nodes. All guards run here before anything is
/// written; every write touches the drift streams so views update live.
class NodeRepository {
  NodeRepository(this._db) : _uuid = const Uuid();

  final AppDatabase _db;
  final Uuid _uuid;

  NodeDao get _dao => _db.nodeDao;

  /// Live stream of every node.
  Stream<List<Node>> watchAll() => _dao.watchAll();

  Future<Node?> byId(String id) async {
    for (final node in await _dao.allNodes()) {
      if (node.id == id) return node;
    }
    return null;
  }

  // ---------- create ----------

  /// Creates a node. [index] is the position among its new siblings;
  /// null appends at the end.
  Future<Node> create({
    required String title,
    String? parentId,
    NodeType type = NodeType.task,
    NodeStatus status = NodeStatus.todo,
    DateTime? dueDate,
    String? notes,
    int? index,
  }) async {
    final siblings = await _dao.childrenOf(parentId);
    final sortOrder =
        siblings.isEmpty ? 0 : siblings.last.sortOrder + 1;
    final id = _uuid.v4();
    final now = DateTime.now();

    await _dao.insertNode(NodesCompanion.insert(
      id: id,
      title: title,
      type: type,
      status: status,
      sortOrder: sortOrder,
      createdAt: now,
      updatedAt: now,
      parentId: Value(parentId),
      dueDate: Value(dueDate),
      notes: Value(notes ?? ''),
    ));

    if (index != null) {
      await moveNode(id, newParentId: parentId, index: index);
    }
    return (await byId(id))!;
  }

  /// Creates a sibling right after [id] (the Enter shortcut).
  Future<Node> createSiblingAfter(
    String id, {
    String title = 'New item',
    NodeType? type,
  }) async {
    final all = await _dao.allNodes();
    final node = _find(all, id);
    if (node == null) {
      return create(title: title, type: type ?? NodeType.task);
    }
    final siblings = siblingsOf(all, node.parentId);
    final idx = siblings.indexWhere((n) => n.id == id);
    return create(
      title: title,
      parentId: node.parentId,
      type: type ?? node.type,
      index: idx + 1,
    );
  }

  /// Creates a sibling directly above [id].
  Future<Node> createSiblingBefore(
    String id, {
    String title = 'New item',
    NodeType? type,
  }) async {
    final all = await _dao.allNodes();
    final node = _find(all, id);
    if (node == null) {
      return create(title: title, type: type ?? NodeType.task);
    }
    final siblings = siblingsOf(all, node.parentId);
    final idx = siblings.indexWhere((n) => n.id == id);
    return create(
      title: title,
      parentId: node.parentId,
      type: type ?? node.type,
      index: idx,
    );
  }

  /// Inserts a step between [parentId] and [childId]: the step takes the
  /// child's slot, the child moves under the step. The child's whole
  /// subtree moves with it.
  Future<Node> insertBetween({
    required String parentId,
    required String childId,
    String title = 'New step',
  }) async {
    final all = await _dao.allNodes();
    final child = _find(all, childId);
    final parent = _find(all, parentId);
    if (child == null || parent == null) {
      throw StateError('Unknown nodes for insertBetween');
    }
    if (child.parentId != parentId) {
      throw ArgumentError('childId is not a direct child of parentId');
    }
    if (!canMoveTo(all, childId, null) || parent.id == childId) {
      throw ArgumentError('Invalid insertBetween arguments');
    }

    final siblings = siblingsOf(all, parentId);
    final idx = siblings.indexWhere((n) => n.id == childId);
    final step = await create(
      title: title,
      parentId: parentId,
      type: NodeType.step,
      index: idx,
    );
    await moveNode(childId, newParentId: step.id, index: 0);
    return (await byId(step.id))!;
  }

  /// Turns [id] into a step whose children are [lines] — one task per
  /// non-empty line, appended after any existing children.
  Future<List<Node>> splitIntoSubtasks(String id, List<String> lines) async {
    final tasks = lines.map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    if (tasks.isEmpty) return const [];

    final node = await byId(id);
    if (node == null) throw StateError('Unknown node: $id');

    await updateFields(id, type: NodeType.step);
    final created = <Node>[];
    for (final title in tasks) {
      created.add(
        await create(title: title, parentId: id, type: NodeType.task),
      );
    }
    return created;
  }

  // ---------- update ----------

  Future<void> updateFields(
    String id, {
    String? title,
    String? notes,
    NodeType? type,
    NodeStatus? status,
    DateTime? dueDate,
    bool clearDueDate = false,
  }) async {
    await (_db.update(_db.nodes)..where((t) => t.id.equals(id))).write(
      NodesCompanion(
        title: title == null ? const Value.absent() : Value(title),
        notes: notes == null ? const Value.absent() : Value(notes),
        type: type == null ? const Value.absent() : Value(type),
        status: status == null ? const Value.absent() : Value(status),
        dueDate: clearDueDate
            ? const Value(null)
            : dueDate == null
                ? const Value.absent()
                : Value(dueDate),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> setStatus(String id, NodeStatus status) =>
      updateFields(id, status: status);

  // ---------- structure ----------

  /// Moves [id] under [newParentId] (null = root) at [index] among its new
  /// siblings. Guards against moving a node into its own descendants.
  Future<void> moveNode(
    String id, {
    String? newParentId,
    required int index,
  }) async {
    final all = await _dao.allNodes();
    final node = _find(all, id);
    if (node == null) throw StateError('Unknown node: $id');
    if (!canMoveTo(all, id, newParentId)) {
      throw ArgumentError('Cannot move a node into its own descendants');
    }

    final siblings = siblingsOf(all, newParentId);
    final order = reorderIds(siblings, id, index);
    final parentChanged = node.parentId != newParentId;

    await _db.transaction(() async {
      if (parentChanged) {
        await (_db.update(_db.nodes)..where((t) => t.id.equals(id))).write(
          NodesCompanion(
            parentId: Value(newParentId),
            updatedAt: Value(DateTime.now()),
          ),
        );
      }
      for (final (i, nodeId) in order.indexed) {
        await (_db.update(_db.nodes)..where((t) => t.id.equals(nodeId)))
            .write(NodesCompanion(sortOrder: Value(i)));
      }
    });
  }

  /// Makes the previous sibling the new parent of [id] (Tab key).
  /// No-op when there is no previous sibling.
  Future<void> indent(String id) async {
    final all = await _dao.allNodes();
    final node = _find(all, id);
    if (node == null) return;

    final siblings = siblingsOf(all, node.parentId);
    final idx = siblings.indexWhere((n) => n.id == id);
    if (idx <= 0) return;

    final newParent = siblings[idx - 1];
    final newSiblings = siblingsOf(all, newParent.id);
    await moveNode(id, newParentId: newParent.id, index: newSiblings.length);
  }

  /// Moves [id] up one level, right after its old parent (Shift+Tab).
  /// No-op on roots.
  Future<void> outdent(String id) async {
    final all = await _dao.allNodes();
    final node = _find(all, id);
    if (node == null || node.parentId == null) return;

    final parent = _find(all, node.parentId!);
    if (parent == null) return;

    final parentSiblings = siblingsOf(all, parent.parentId);
    final idx = parentSiblings.indexWhere((n) => n.id == parent.id);
    await moveNode(id, newParentId: parent.parentId, index: idx + 1);
  }

  // ---------- delete + undo ----------

  /// Deletes [id] and all its descendants. Returns the removed rows so the
  /// caller can offer Undo ([restore] re-inserts them with original ids).
  Future<List<Node>> deleteWithDescendants(String id) async {
    final all = await _dao.allNodes();
    final node = _find(all, id);
    if (node == null) return const [];

    final removed = [node, ...descendantsFrom(all, id)];
    await _dao.deleteWithDescendants(id);
    return removed;
  }

  Future<void> restore(List<Node> rows) => _dao.insertRows(rows);

  Node? _find(List<Node> nodes, String id) {
    for (final node in nodes) {
      if (node.id == id) return node;
    }
    return null;
  }
}
