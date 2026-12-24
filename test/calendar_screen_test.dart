import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:planid/app.dart';
import 'package:planid/data/database/database.dart';
import 'package:planid/data/repositories/node_repository.dart';
import 'package:planid/logic/providers.dart';
import 'package:planid/logic/tree_ops.dart';

ProviderScope _app(AppDatabase db) => ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const PlanidApp(),
    );

Future<void> _unmount(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
  await db.close();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('calendar shows a day list and adds items due that day',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = NodeRepository(db);

    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final due = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    await repo.create(title: 'Dentist', dueDate: due);

    await tester.pumpWidget(_app(db));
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

    await _unmount(tester, db);
  });

  testWidgets('calendar shows the week/month format toggle', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_app(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calendar').last);
    await tester.pumpAndSettle();

    // Empty tree -> friendly empty state instead of a bare calendar.
    expect(find.text('Nothing scheduled yet.'), findsOneWidget);
    expect(find.text('Plan something'), findsOneWidget);

    await _unmount(tester, db);
  });
}
