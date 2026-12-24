part of 'database.dart';

/// SQL access for [Nodes].
@DriftAccessor(tables: [Nodes])
class NodeDao extends DatabaseAccessor<AppDatabase> with _$NodeDaoMixin {
  NodeDao(super.db);

  /// Live stream of every node.
  Stream<List<Node>> watchAll() {
    return (select(nodes)
          ..orderBy([(u) => OrderingTerm.asc(u.sortOrder)]))
        .watch();
  }

  Future<List<Node>> allNodes() => select(nodes).get();

  /// Direct children of [parentId] (null = roots), ordered by sortOrder.
  Future<List<Node>> childrenOf(String? parentId) {
    return (select(nodes)
          ..where((u) => u.parentId.equalsNullable(parentId))
          ..orderBy([(u) => OrderingTerm.asc(u.sortOrder)]))
        .get();
  }

  /// Deletes [id] and every descendant in one atomic statement.
  /// Uses [customUpdate] (not [customStatement]) so drift's stream queries
  /// are notified and every view refreshes live.
  Future<int> deleteWithDescendants(String id) {
    return customUpdate(
      'WITH RECURSIVE sub(id) AS ('
      'SELECT id FROM nodes WHERE id = ? '
      'UNION ALL SELECT n.id FROM nodes n JOIN sub s ON n.parent_id = s.id) '
      'DELETE FROM nodes WHERE id IN (SELECT id FROM sub)',
      variables: [Variable(id)],
      updates: {nodes},
      updateKind: UpdateKind.delete,
    );
  }

  Future<void> insertNode(NodesCompanion entry) => into(nodes).insert(entry);

  /// Re-inserts previously deleted rows (Undo) with their original ids.
  Future<void> insertRows(List<Node> rows) =>
      batch((b) => b.insertAll(nodes, rows));
}
