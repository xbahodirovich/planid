import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:planid/data/model/node.dart';
import 'package:planid/data/repositories/node_repository.dart';
import 'helpers/pump_app.dart';

void main() {
  testWidgets('diagram is the default tree view on wide windows',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final goal = await repo.create(title: 'Learn piano', type: NodeType.goal);
    await repo.create(title: 'Practice scales', parentId: goal.id);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tree').last);
    await tester.pumpAndSettle();

    // Diagram by default: both cards render, no indented list rows.
    expect(find.text('Learn piano'), findsOneWidget);
    expect(find.text('Practice scales'), findsOneWidget);
    expect(find.text('0/1'), findsOneWidget); // parent progress badge
    expect(find.byIcon(Icons.fit_screen_outlined), findsOneWidget);

    await unmountApp(tester, db);
  });

  testWidgets('diagram action bar adds a child via the typed dialog',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final goal = await repo.create(title: 'Learn piano', type: NodeType.goal);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tree').last);
    await tester.pumpAndSettle();

    // Select the goal -> action bars appear (diagram + detail panel).
    await tester.tap(find.text('Learn piano'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byTooltip('Add child'), findsNWidgets(2));

    // Add child creates immediately and selects it for renaming.
    await tester.tap(find.byTooltip('Add child').first);
    await tester.pumpAndSettle();

    final all = await db.select(db.nodes).get();
    final child = all.firstWhere((n) => n.title == 'New item');
    expect(child.parentId, goal.id);
    expect(child.type, NodeType.task);
    expect(
      find.widgetWithText(TextField, 'New item'),
      findsOneWidget,
    ); // selected in the detail panel, ready to rename
  });

  testWidgets('the type chooser in the create dialog persists', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    await repo.create(title: 'Seed', type: NodeType.task);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tree').last);
    await tester.pumpAndSettle();

    // New item via Ctrl+N (tests run as Android) opens the create dialog
    // with the type chooser.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.text('Idea'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(
      find.widgetWithText(TextField, 'What is it?'),
      'World peace',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create'));
    await tester.pumpAndSettle();

    final all = await db.select(db.nodes).get();
    expect(
      all.firstWhere((n) => n.title == 'World peace').type,
      NodeType.idea,
    );

    await unmountApp(tester, db);
  });
}
