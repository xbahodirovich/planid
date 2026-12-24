import 'package:flutter_test/flutter_test.dart';

import 'package:planid/data/database/database.dart';
import 'package:planid/data/model/node.dart';
import 'package:planid/logic/tree_ops.dart';

Node _node(
  String id, {
  String? parent,
  required int sort,
}) {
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
  group('canMoveTo', () {
    test('rejects moving a node into itself', () {
      expect(canMoveTo(_tree, 'b', 'b'), isFalse);
    });

    test('rejects moving a node into its own child', () {
      expect(canMoveTo(_tree, 'b', 'b1'), isFalse);
    });

    test('rejects moving a node into a deep descendant', () {
      expect(canMoveTo(_tree, 'b', 'b1a'), isFalse);
    });

    test('allows moving to an unrelated parent', () {
      expect(canMoveTo(_tree, 'b1a', 'a'), isTrue);
    });

    test('allows moving to the root level', () {
      expect(canMoveTo(_tree, 'b1', null), isTrue);
    });

    test('allows moving a leaf anywhere in the tree', () {
      expect(canMoveTo(_tree, 'c', 'b1a'), isTrue);
    });
  });

  group('reorderIds', () {
    test('reorders within the same sibling list', () {
      final siblings = siblingsOf(_tree, 'goal'); // a, b, c
      final order = reorderIds(siblings, 'a', 2);
      expect(order, ['b', 'c', 'a']);
    });

    test('inserts a node joining from another parent', () {
      final siblings = siblingsOf(_tree, 'goal'); // a, b, c
      final order = reorderIds(siblings, 'b1a', 1);
      expect(order, ['a', 'b1a', 'b', 'c']);
    });

    test('clamps out-of-range indices', () {
      final siblings = siblingsOf(_tree, 'goal');
      expect(reorderIds(siblings, 'a', 99), ['b', 'c', 'a']);
      expect(reorderIds(siblings, 'a', -5), ['a', 'b', 'c']);
    });

    test('handles an empty destination list', () {
      expect(reorderIds(const [], 'x', 0), ['x']);
    });
  });

  group('siblingsOf', () {
    test('returns siblings ordered by sortOrder', () {
      final siblings = siblingsOf(_tree, 'goal').map((n) => n.id);
      expect(siblings, ['a', 'b', 'c']);
    });

    test('returns roots for a null parent', () {
      final roots = siblingsOf(_tree, null).map((n) => n.id);
      expect(roots, ['goal']);
    });
  });

  group('descendantsFrom', () {
    test('returns all strict descendants, depth-first', () {
      final ids = descendantsFrom(_tree, 'b').map((n) => n.id).toList();
      expect(ids, ['b1', 'b1a']);
    });

    test('excludes the node itself', () {
      expect(descendantsFrom(_tree, 'b').map((n) => n.id), isNot(contains('b')));
    });

    test('a leaf has no descendants', () {
      expect(descendantsFrom(_tree, 'c'), isEmpty);
    });
  });

  group('dropIndex', () {
    test('before target is a no-op when already directly above it', () {
      final siblings = siblingsOf(_tree, 'goal'); // a, b, c
      expect(
        dropIndex(siblings, 'a', 'b', before: true),
        0,
      ); // [a, b, c] unchanged
    });

    test('after target moves below it', () {
      final siblings = siblingsOf(_tree, 'goal');
      expect(dropIndex(siblings, 'a', 'b', before: false), 1); // [b, a, c]
    });

    test('moving up accounts for the freed slot', () {
      final siblings = siblingsOf(_tree, 'goal'); // a, b, c
      // Move c before a: without c the target a is still at 0.
      expect(dropIndex(siblings, 'c', 'a', before: true), 0);
    });

    test('target from another parent list appends gracefully', () {
      final siblings = siblingsOf(_tree, 'goal');
      expect(dropIndex(siblings, 'b1a', 'b', before: false), 2); // a, b, +1
    });
  });

  group('indexOf', () {
    test('finds the position among siblings', () {
      expect(indexOf(_tree, 'b'), 1);
      expect(indexOf(_tree, 'goal'), 0);
    });

    test('returns -1 for unknown nodes', () {
      expect(indexOf(_tree, 'nope'), -1);
    });
  });
}
