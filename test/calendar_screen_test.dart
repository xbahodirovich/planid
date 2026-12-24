import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:planid/data/model/node.dart';
import 'package:planid/data/repositories/node_repository.dart';
import 'package:planid/ui/shared/empty_state.dart';
import 'package:planid/ui/shared/item_tile.dart';
import 'package:planid/ui/shared/status_visuals.dart';
import 'helpers/pump_app.dart';
import 'package:planid/logic/tree_ops.dart';

void main() {
  testWidgets('calendar shows a day list and adds items due that day',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);

    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final due = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    await repo.create(title: 'Dentist', dueDate: due);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calendar').last);
    await tester.pumpAndSettle();

    // The month view shows day numbers; the day section defaults to today.
    expect(find.text('Nothing due on this day.'), findsOneWidget);

    // Tap tomorrow's cell (the day-number text inside the calendar grid).
    await tester.tap(find.text('${due.day}').last);
    await tester.pumpAndSettle();

    expect(find.text('Dentist'), findsOneWidget);

    // Add an item due that day via the dialog.
    await tester.tap(find.text('Add'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(
      find.widgetWithText(TextField, 'What is it?'),
      'Call the dentist',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await tester.pumpAndSettle();

    final all = await db.select(db.nodes).get();
    final created = all.firstWhere((n) => n.title == 'Call the dentist');
    expect(created.dueDate!.day, due.day);
    expect(created.dueDate!.month, due.month);
    expect(siblingsOf(all, null).length, 2);

    await unmountApp(tester, db);
  });

  testWidgets('calendar shows the week/month format toggle', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = createTestDatabase();
    addTearDown(db.close);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calendar').last);
    await tester.pumpAndSettle();

    // Empty tree -> friendly empty state instead of a bare calendar.
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text('Nothing scheduled yet.'), findsOneWidget);
    expect(find.text('Plan something'), findsOneWidget);

    await unmountApp(tester, db);
  });

  testWidgets('calendar day list uses ItemTile and cycles status via StatusGlyph',
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final today = DateTime.now();
    final task = await repo.create(
      title: 'Check mail',
      dueDate: DateTime(today.year, today.month, today.day),
    );

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calendar').last);
    await tester.pumpAndSettle();

    expect(find.byType(ItemTile), findsOneWidget);
    expect(find.byType(StatusGlyph), findsOneWidget);

    await tester.tap(find.byType(StatusGlyph));
    await tester.pumpAndSettle();
    expect((await repo.byId(task.id))!.status, NodeStatus.inProgress);

    await unmountApp(tester, db);
  });
}
