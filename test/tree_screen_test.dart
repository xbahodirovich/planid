import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:planid/app.dart';
import 'package:planid/data/database/database.dart';
import 'package:planid/data/model/node.dart';
import 'package:planid/data/repositories/node_repository.dart';
import 'package:planid/logic/providers.dart';
import 'package:planid/ui/tree/diagram/diagram_view.dart';
import 'package:planid/ui/tree/tree_list_view.dart';
import 'package:planid/logic/tree_ops.dart';

/// Unmounts the app so active drift stream subscriptions (and their
/// internal timers) are cancelled before the test's timer check runs.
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
  testWidgets('tree lists items, indents with Tab, adds siblings with Enter',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = NodeRepository(db);

    final goal = await repo.create(title: 'Learn piano', type: NodeType.goal);
    await repo.create(title: 'Practice scales', parentId: goal.id);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const PlanidApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Switch to the Tree screen via the sidebar; the drag tests exercise
    // the list view, so switch off the default diagram.
    await tester.tap(find.text('Tree').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.format_list_bulleted));
    await tester.pumpAndSettle();

    expect(find.text('Learn piano'), findsOneWidget);
    expect(find.text('Practice scales'), findsOneWidget);

    // Tap the goal row -> it becomes selected and shows in the side panel.
    // Timed pumps, not pumpAndSettle: the detail form has a blinking cursor.
    await tester.tap(find.text('Learn piano'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Goal'), findsOneWidget); // type segmented control

    // Tab indents the selected node under its previous sibling — it has
    // none, so this must be a no-op.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump(const Duration(milliseconds: 200));
    expect((await repo.byId(goal.id))!.parentId, isNull);

    // Enter adds a sibling right below the selected node.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 200));

    final all = await db.select(db.nodes).get();
    final roots = siblingsOf(all, null).map((n) => n.title).toList();
    expect(roots, ['Learn piano', 'New item']);

    await _unmount(tester, db);
  });

  testWidgets('detail sheet delete offers undo', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = NodeRepository(db);
    await repo.create(title: 'Temp item');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const PlanidApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Narrow layout: switch to Tree via the bottom bar.
    await tester.tap(find.text('Tree').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Temp item'));
    await tester.pump(const Duration(milliseconds: 400));

    // Bottom sheet is open with the detail form; scroll to its delete
    // button — the form is taller than the sheet at this window size.
    expect(find.text('Delete'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Delete'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Delete'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));

    // Confirm in the dialog, then let the dialog close, the delete land,
    // the sheet close, and the tree rebuild.
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.textContaining('Deleted'), findsOneWidget); // snackbar
    expect(find.text('Temp item'), findsNothing);

    // Undo restores it — wait for the snackbar entrance to finish.
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Undo'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Temp item'), findsOneWidget);

    await _unmount(tester, db);
  });

  testWidgets('dragging a row below another reorders the siblings',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final a = await repo.create(title: 'Alpha');
    final b = await repo.create(title: 'Beta');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const PlanidApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tree').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.format_list_bulleted));
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('LIST VIEWS: ${find.byType(TreeListView).evaluate().length}');
    // ignore: avoid_print
    print('DIAGRAM VIEWS: ${find.byType(DiagramView).evaluate().length}');

    // Widget tests run as Android: rows use LongPressDraggable.
    // +58 from Alpha's center lands in Beta's lower third (after-zone).
    // ignore: avoid_print
    print('ALPHA: ${tester.getRect(find.text('Alpha'))}');
    // ignore: avoid_print
    print('BETA: ${tester.getRect(find.text('Beta'))}');
    final from = tester.getCenter(find.text('Alpha'));
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600)); // long-press delay
    await gesture.moveBy(const Offset(0, 64));
    await tester.pump();
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));

    final all = await db.select(db.nodes).get();
    expect(siblingsOf(all, null).map((n) => n.id), [b.id, a.id]);

    await _unmount(tester, db);
  });

  testWidgets('dropping a parent onto its own child is refused with a note',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final parent = await repo.create(title: 'Parent');
    await repo.create(title: 'Child', parentId: parent.id);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const PlanidApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tree').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.format_list_bulleted));
    await tester.pumpAndSettle();

    // Parent (row 0) onto Child (row 1, middle = child zone).
    final from = tester.getCenter(find.text('Parent'));
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveBy(const Offset(0, 45));
    await tester.pump();
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining("Can't move"), findsOneWidget);
    expect((await repo.byId(parent.id))!.parentId, isNull);

    await _unmount(tester, db);
  });
}
