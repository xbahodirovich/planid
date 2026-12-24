import 'package:flutter_test/flutter_test.dart';

import 'package:planid/data/database/database.dart';
import 'package:planid/data/model/node.dart';
import 'package:planid/logic/reminders.dart';

Node _node(
  String id, {
  DateTime? due,
  NodeStatus status = NodeStatus.todo,
}) {
  final now = DateTime(2026, 1, 1);
  return Node(
    id: id,
    parentId: null,
    title: id,
    notes: '',
    type: NodeType.task,
    status: status,
    dueDate: due,
    sortOrder: 0,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  final now = DateTime(2026, 3, 10, 12, 0); // noon

  test('future-dated todo gets a reminder at 09:00 on its due day', () {
    final fire = reminderTimeFor(
      _node('a', due: DateTime(2026, 3, 12)),
      now: now,
    );
    expect(fire, DateTime(2026, 3, 12, 9));
  });

  test('due today before 09:00 still fires at 09:00 today', () {
    final fire = reminderTimeFor(
      _node('a', due: DateTime(2026, 3, 10, 18)),
      now: DateTime(2026, 3, 10, 8, 0),
    );
    expect(fire, DateTime(2026, 3, 10, 9));
  });

  test('due today after 09:00 gets no reminder (past)', () {
    final fire = reminderTimeFor(
      _node('a', due: DateTime(2026, 3, 10, 18)),
      now: now,
    );
    expect(fire, isNull);
  });

  test('due day already past (09:00 gone) gets no reminder', () {
    final fire = reminderTimeFor(
      _node('a', due: DateTime(2026, 3, 9, 18)),
      now: now,
    );
    expect(fire, isNull);
  });

  test('done items never remind', () {
    final fire = reminderTimeFor(
      _node('a', due: DateTime(2026, 3, 12), status: NodeStatus.done),
      now: now,
    );
    expect(fire, isNull);
  });

  test('undated items never remind', () {
    expect(reminderTimeFor(_node('a'), now: now), isNull);
  });

  test('in-progress items still remind', () {
    final fire = reminderTimeFor(
      _node('a', due: DateTime(2026, 3, 12), status: NodeStatus.inProgress),
      now: now,
    );
    expect(fire, isNotNull);
  });

  test('notification ids are stable and positive', () {
    final node = _node('same-id');
    expect(notificationIdFor(node), notificationIdFor(node));
    expect(notificationIdFor(node), isNonNegative);
  });
}
