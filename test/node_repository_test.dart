import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:planid/data/database/database.dart';
import 'package:planid/data/model/node.dart';
import 'package:planid/data/repositories/node_repository.dart';
import 'package:planid/logic/tree_ops.dart';

void main() {
  late AppDatabase db;
  late NodeRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = NodeRepository(db);
  });

  tearDown(() => db.close());

  Future<List<Node>> nodes() => db.select(db.nodes).get();

  Future<List<String>> rootOrder() async =>
      siblingsOf(await nodes(), null).map((n) => n.id).toList();

  test('create appends siblings in order', () async {
    final a = await repo.create(title: 'a');
    final b = await repo.create(title: 'b');
    final c = await repo.create(title: 'c');

    expect(await rootOrder(), [a.id, b.id, c.id]);
  });

  test('create with index inserts at that position', () async {
    final a = await repo.create(title: 'a');
    final b = await repo.create(title: 'b');
    final c = await repo.create(title: 'c');

    final x = await repo.create(title: 'x', index: 1);

    expect(await rootOrder(), [a.id, x.id, b.id, c.id]);
  });

  test('moveNode rejects moving a parent into its own descendant', () async {
    final parent = await repo.create(title: 'parent');
    final child = await repo.create(title: 'child', parentId: parent.id);
    await repo.create(title: 'grandchild', parentId: child.id);

    await expectLater(
      repo.moveNode(parent.id, newParentId: child.id, index: 0),
      throwsArgumentError,
    );

    // The rejected move must not have changed anything.
    expect(
      (await repo.byId(parent.id))!.parentId,
      isNull,
    );
  });

  test('moveNode allows re-parenting to an unrelated branch', () async {
    final p1 = await repo.create(title: 'p1');
    final p2 = await repo.create(title: 'p2');
    final child = await repo.create(title: 'child', parentId: p1.id);
    await repo.create(title: 'child2', parentId: p1.id);

    await repo.moveNode(child.id, newParentId: p2.id, index: 0);

    final all = await nodes();
    expect(siblingsOf(all, p2.id).map((n) => n.id), [child.id]);
    expect(siblingsOf(all, p1.id).map((n) => n.title), ['child2']);
  });

  test('moveNode reorders within the same parent', () async {
    final a = await repo.create(title: 'a');
    final b = await repo.create(title: 'b');
    final c = await repo.create(title: 'c');

    await repo.moveNode(a.id, newParentId: null, index: 2);

    expect(await rootOrder(), [b.id, c.id, a.id]);
  });

  test('indent makes the previous sibling the parent', () async {
    final a = await repo.create(title: 'a');
    final b = await repo.create(title: 'b');

    await repo.indent(b.id);

    expect((await repo.byId(b.id))!.parentId, a.id);
  });

  test('indent is a no-op for the first sibling', () async {
    final a = await repo.create(title: 'a');
    await repo.indent(a.id);
    expect((await repo.byId(a.id))!.parentId, isNull);
  });

  test('outdent moves the node right after its old parent', () async {
    final a = await repo.create(title: 'a');
    final b = await repo.create(title: 'b');
    final child = await repo.create(title: 'child', parentId: b.id);

    await repo.outdent(child.id);

    expect(await rootOrder(), [a.id, b.id, child.id]);
    expect((await repo.byId(child.id))!.parentId, isNull);
  });

  test('outdent is a no-op for roots', () async {
    final a = await repo.create(title: 'a');
    await repo.outdent(a.id);
    expect((await repo.byId(a.id))!.parentId, isNull);
  });

  test('deleteWithDescendants removes the subtree; restore undoes it',
      () async {
    final parent = await repo.create(title: 'parent');
    final child = await repo.create(title: 'child', parentId: parent.id);
    await repo.create(title: 'grandchild', parentId: child.id);
    final other = await repo.create(title: 'other');

    final removed = await repo.deleteWithDescendants(parent.id);
    expect(removed.length, 3);

    final remaining = await nodes();
    expect(remaining.map((n) => n.id), [other.id]);

    await repo.restore(removed);
    final restored = await nodes();
    expect(restored.length, 4);
    expect(
      restored.firstWhere((n) => n.id == child.id).parentId,
      parent.id,
    );
    expect(
      restored.firstWhere((n) => n.title == 'grandchild').parentId,
      child.id,
    );
  });

  test('updateFields renames, keeps the due date, and can clear it',
      () async {
    final node = await repo.create(title: 'a', dueDate: DateTime(2026, 3, 1));
    final before = (await repo.byId(node.id))!;

    // Ensure the clock visibly moves between create and update.
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repo.updateFields(node.id, title: 'renamed');
    final after = (await repo.byId(node.id))!;
    expect(after.title, 'renamed');
    expect(after.dueDate, isNotNull);
    expect(after.updatedAt.isAfter(before.updatedAt), isTrue);

    await repo.updateFields(node.id, clearDueDate: true);
    expect((await repo.byId(node.id))!.dueDate, isNull);
  });

  test('setStatus is persisted', () async {
    final node = await repo.create(title: 'a');
    await repo.setStatus(node.id, NodeStatus.done);
    expect((await repo.byId(node.id))!.status, NodeStatus.done);
  });

  test('watchAll streams live updates', () async {
    final emitted = <List<Node>>[];
    final sub = repo.watchAll().listen(emitted.add);
    addTearDown(sub.cancel);

    // Drift stream queries emit the current state immediately.
    await Future<void>.delayed(Duration.zero);
    expect(emitted, isNotEmpty);
    expect(emitted.first, isEmpty);

    await repo.create(title: 'a');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(emitted.last.length, 1);
  });

  test('createSiblingAfter inserts right below the given node', () async {
    final a = await repo.create(title: 'a');
    final b = await repo.create(title: 'b');
    final s = await repo.createSiblingAfter(a.id, title: 's');

    expect(await rootOrder(), [a.id, s.id, b.id]);
  });

  test('dueDate survives a create/read round trip on the same day',
      () async {
    final day = DateTime(2026, 5, 4);
    final node = await repo.create(title: 'dated', dueDate: day);
    final read = (await repo.byId(node.id))!;
    expect(read.dueDate!.year, 2026);
    expect(read.dueDate!.month, 5);
    expect(read.dueDate!.day, 4);
  });

  test('a child whose parent row vanished keeps its row and dangling parent',
      () async {
    final parent = await repo.create(title: 'parent');
    final child = await repo.create(title: 'child', parentId: parent.id);

    // Delete the parent row directly, bypassing the repository cascade.
    await (db.delete(db.nodes)..where((t) => t.id.equals(parent.id))).go();

    // The data is intact; the tree view treats missing parents as roots.
    final all = await nodes();
    expect(all, hasLength(1));
    expect(all.single.id, child.id);
    expect(all.single.parentId, parent.id);
  });

  test('deleting the last root leaves an empty tree', () async {
    final a = await repo.create(title: 'a');
    await repo.deleteWithDescendants(a.id);
    expect(await nodes(), isEmpty);
  });

  test('insertBetween slots a step in front of the child', () async {
    final goal = await repo.create(title: 'goal');
    final child = await repo.create(title: 'child', parentId: goal.id);
    await repo.create(title: 'sibling', parentId: goal.id);

    final step = await repo.insertBetween(
      parentId: goal.id,
      childId: child.id,
    );

    expect(step.type, NodeType.step);
    expect(step.parentId, goal.id);

    final all = await nodes();
    expect(siblingsOf(all, goal.id).map((n) => n.title),
        ['New step', 'sibling']);
    expect(
      siblingsOf(all, step.id).map((n) => n.title),
      ['child'],
    );
    expect(
      (await repo.byId(child.id))!.parentId,
      step.id,
    );
  });

  test('insertBetween rejects a child from another parent', () async {
    final p1 = await repo.create(title: 'p1');
    final p2 = await repo.create(title: 'p2');
    final other = await repo.create(title: 'other', parentId: p2.id);

    await expectLater(
      repo.insertBetween(parentId: p1.id, childId: other.id),
      throwsArgumentError,
    );
  });

  test('splitIntoSubtasks turns the node into a step with children',
      () async {
    final node = await repo.create(title: 'Big task');
    await repo.create(title: 'existing child', parentId: node.id);

    final created = await repo.splitIntoSubtasks(node.id, [
      ' first line ',
      '',
      'second line',
    ]);

    expect(created.map((n) => n.title), ['first line', 'second line']);
    final updated = (await repo.byId(node.id))!;
    expect(updated.type, NodeType.step);
    for (final task in created) {
      expect(task.parentId, node.id);
      expect(task.type, NodeType.task);
    }
    // Existing children stay ahead of the new ones.
    final all = await nodes();
    expect(
      siblingsOf(all, node.id).map((n) => n.title),
      ['existing child', 'first line', 'second line'],
    );
  });

  test('splitIntoSubtasks ignores blank lines and no-ops on empty input',
      () async {
    final node = await repo.create(title: 'a');
    expect(await repo.splitIntoSubtasks(node.id, ['  ', '']), isEmpty);
    expect((await repo.byId(node.id))!.type, NodeType.task);
  });
}
