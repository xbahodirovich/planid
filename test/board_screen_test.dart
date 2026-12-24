import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:planid/app.dart';
import 'package:planid/data/database/database.dart';
import 'package:planid/data/model/node.dart';
import 'package:planid/data/repositories/node_repository.dart';
import 'package:planid/logic/providers.dart';

ProviderScope _app(AppDatabase db) => ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const PlanidApp(),
    );

Future<void> _unmount(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  // Drain drift's stream-close chain: each cancelled stream query defers
  // cleanup with a zero-duration timer, and db.close() awaits them all.
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
  await db.close();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('board shows leaf cards grouped by status with parent names',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = NodeRepository(db);

    final goal = await repo.create(title: 'Learn piano', type: NodeType.goal);
    final practice = await repo.create(
      title: 'Practice scales',
      parentId: goal.id,
    );
    await repo.create(title: 'Book a teacher', parentId: goal.id);
    await repo.setStatus(practice.id, NodeStatus.inProgress);
    // A root task too — leaves show without a parent line.
    await repo.create(title: 'Buy a notebook');

    await tester.pumpWidget(_app(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Board').last);
    await tester.pumpAndSettle();

    expect(find.text('To do'), findsWidgets);
    expect(find.text('In progress'), findsWidgets);
    expect(find.text('Done'), findsWidgets);
    expect(find.text('Practice scales'), findsOneWidget);
    expect(find.text('in Learn piano'), findsNWidgets(2));
    expect(find.text('Buy a notebook'), findsOneWidget);
    // The parent goal itself is not a leaf and must not appear.
    expect(find.text('Learn piano'), findsNothing);

    await _unmount(tester, db);
  });

  testWidgets('dragging a card between columns changes its status',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final task = await repo.create(title: 'Water the plants');

    await tester.pumpWidget(_app(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Board').last);
    await tester.pumpAndSettle();

    final from = tester.getCenter(find.text('Water the plants'));
    final to = tester.getCenter(find.text('In progress').last);
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600)); // long-press delay
    await gesture.moveBy(Offset(to.dx - from.dx, to.dy - from.dy));
    await tester.pump();
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));

    expect((await repo.byId(task.id))!.status, NodeStatus.inProgress);

    await _unmount(tester, db);
  });

  testWidgets('phones build board pages lazily and show the last one',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final done = await repo.create(title: 'Finished thing');
    await repo.setStatus(done.id, NodeStatus.done);

    await tester.pumpWidget(_app(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Board').last);
    await tester.pumpAndSettle();

    expect(find.byType(PageView), findsOneWidget);
    expect(find.text('Finished thing'), findsNothing); // Done is page 3

    // Drive the pager directly. Synthetic flings stall the fake-async
    // PageView settle (known issue); jumping the controller still
    // exercises lazy page building and the indicator.
    final controller =
        tester.widget<PageView>(find.byType(PageView)).controller!;
    controller.jumpToPage(2);
    await tester.pumpAndSettle();

    expect(find.text('Finished thing'), findsOneWidget);

    await _unmount(tester, db);
  });
}
