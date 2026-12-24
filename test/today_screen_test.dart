import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:planid/data/model/node.dart';
import 'package:planid/data/repositories/node_repository.dart';
import 'helpers/pump_app.dart';

void main() {
  testWidgets('today shows overdue, due today, in progress and inbox',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);

    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    await repo.create(
      title: 'Late library book',
      dueDate: DateTime(yesterday.year, yesterday.month, yesterday.day),
    );
    await repo.create(title: 'Pay rent', dueDate: DateTime.now());
    final project = await repo.create(title: 'Side project');
    await repo.setStatus(project.id, NodeStatus.inProgress);
    await repo.create(title: 'Read that article'); // Inbox
    final finished = await repo.create(title: 'Old done thing');
    await repo.setStatus(finished.id, NodeStatus.done);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();

    expect(find.text('Overdue'), findsOneWidget);
    expect(find.text('Due today'), findsOneWidget);
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('Inbox'), findsOneWidget);
    expect(find.text('Late library book'), findsOneWidget);
    expect(find.text('Pay rent'), findsOneWidget);
    expect(find.text('Side project'), findsOneWidget);
    expect(find.text('Read that article'), findsOneWidget);
    // Done items stay off Today.
    expect(find.text('Old done thing'), findsNothing);

    await unmountApp(tester, db);
  });

  testWidgets('quick capture adds an undated root item to Inbox',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = createTestDatabase();
    addTearDown(db.close);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Add an item…'),
      'Buy stamps',
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    final all = await db.select(db.nodes).get();
    expect(all, hasLength(1));
    expect(all.single.title, 'Buy stamps');
    expect(all.single.dueDate, isNull); // Inbox, not Today
    expect(all.single.status, NodeStatus.todo);
    expect(find.text('Inbox'), findsOneWidget);
    expect(find.text('Buy stamps'), findsOneWidget);

    await unmountApp(tester, db);
  });

  testWidgets('today shows the calm empty state when nothing is due',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = createTestDatabase();
    addTearDown(db.close);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();

    expect(find.text('Nothing due today. Enjoy the calm.'), findsOneWidget);
    expect(find.text('Add an item'), findsOneWidget);

    await unmountApp(tester, db);
  });

  testWidgets('Ctrl+N focuses quick capture on Today and narrow FAB works',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = createTestDatabase();
    addTearDown(db.close);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();

    // Ctrl+N on Today focuses the quick-capture field.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump(const Duration(milliseconds: 200));

    final editable = find.descendant(
      of: find.widgetWithText(TextField, 'Add an item…'),
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);

    // Narrow FAB on Board opens the create dialog.
    await tester.tap(find.text('Board').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.widgetWithText(TextField, 'What is it?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await unmountApp(tester, db);
  });
}
