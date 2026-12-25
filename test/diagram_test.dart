import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:planid/core/theme/app_colors.dart';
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

  testWidgets('orientation toggle moves subtasks below the goal',
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final goal = await repo.create(title: 'Goal', type: NodeType.goal);
    await repo.create(title: 'First', parentId: goal.id);
    await repo.create(title: 'Second', parentId: goal.id);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tree').last);
    await tester.pumpAndSettle();

    // Horizontal default: children to the right, stacked top to bottom.
    var goalCenter = tester.getCenter(find.text('Goal'));
    var firstCenter = tester.getCenter(find.text('First'));
    var secondCenter = tester.getCenter(find.text('Second'));
    expect(firstCenter.dx, greaterThan(goalCenter.dx));
    expect(secondCenter.dx, closeTo(firstCenter.dx, 0.01));
    expect(secondCenter.dy, greaterThan(firstCenter.dy));

    // Switch to vertical: subtasks in a row below the goal.
    await tester.tap(find.byTooltip('Show subtasks below'));
    await tester.pumpAndSettle();

    goalCenter = tester.getCenter(find.text('Goal'));
    firstCenter = tester.getCenter(find.text('First'));
    secondCenter = tester.getCenter(find.text('Second'));
    expect(firstCenter.dy, greaterThan(goalCenter.dy));
    expect(secondCenter.dy, closeTo(firstCenter.dy, 0.01));
    expect(secondCenter.dx, greaterThan(firstCenter.dx));
    expect(find.byTooltip('Show branches to the right'), findsOneWidget);

    // Switch back to horizontal.
    await tester.tap(find.byTooltip('Show branches to the right'));
    await tester.pumpAndSettle();
    firstCenter = tester.getCenter(find.text('First'));
    secondCenter = tester.getCenter(find.text('Second'));
    expect(secondCenter.dy, greaterThan(firstCenter.dy));
    expect(secondCenter.dx, closeTo(firstCenter.dx, 0.01));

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
    await tester.pump(const Duration(milliseconds: 400));

    final all = await db.select(db.nodes).get();
    final child = all.firstWhere((n) => n.title == 'New item');
    expect(child.parentId, goal.id);
    expect(child.type, NodeType.task);
    expect(
      find.widgetWithText(TextField, 'New item'),
      findsOneWidget,
    ); // selected in the detail panel, ready to rename
    final editable = find.descendant(
      of: find.widgetWithText(TextField, 'New item'),
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);

    await unmountApp(tester, db);
  });

  testWidgets('adding a child expands a collapsed parent', (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final goal = await repo.create(title: 'Learn piano', type: NodeType.goal);
    await repo.create(title: 'Existing', parentId: goal.id);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tree').last);
    await tester.pumpAndSettle();

    // Collapse the goal so Existing disappears.
    await tester.tap(find.byIcon(Icons.expand_less));
    await tester.pumpAndSettle();
    expect(find.text('Existing'), findsNothing);

    // Select goal and add child -> parent expands, both children appear.
    await tester.tap(find.text('Learn piano'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byTooltip('Add child').first);
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Existing'), findsOneWidget);
    expect(find.text('New item'), findsWidgets);

    await unmountApp(tester, db);
  });

  testWidgets('rightmost diagram action bar delete button works with undo',
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final root = await repo.create(title: 'Root', type: NodeType.goal);
    final mid = await repo.create(title: 'Middle', parentId: root.id);
    await repo.create(title: 'Leaf', parentId: mid.id);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tree').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Leaf'));
    await tester.pump(const Duration(milliseconds: 300));

    // Delete from the diagram card's action bar (rightmost column).
    await tester.tap(find.byTooltip('Delete').first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Leaf'), findsNothing);
    expect(find.textContaining('Deleted'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Undo'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Leaf'), findsOneWidget);

    await unmountApp(tester, db);
  });

  testWidgets('diagram action bar supports insert step, split, and add above',
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final goal = await repo.create(title: 'Goal', type: NodeType.goal);
    final child = await repo.create(title: 'Child', parentId: goal.id);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tree').last);
    await tester.pumpAndSettle();

    // Insert step between Goal and Child.
    await tester.tap(find.text('Child'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester
        .tap(find.byTooltip('Insert step between parent and this item').first);
    await tester.pump(const Duration(milliseconds: 400));

    final afterInsert = await db.select(db.nodes).get();
    final step = afterInsert.firstWhere((n) => n.title == 'New step');
    expect(step.parentId, goal.id);
    expect(afterInsert.firstWhere((n) => n.id == child.id).parentId, step.id);

    // Split step into subtasks.
    await tester.tap(find.byTooltip('Split into subtasks').first);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(
      find.widgetWithText(TextField, 'One task per line'),
      'Alpha\nBeta',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Split'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Alpha'), findsWidgets);
    expect(find.text('Beta'), findsWidgets);

    // Re-fit after splitting deeper so the new column is inside the viewport.
    await tester.tap(find.byIcon(Icons.fit_screen_outlined));
    await tester.pump(const Duration(milliseconds: 200));

    // Add task above Alpha.
    await tester.tap(find.text('Alpha').first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byTooltip('Add task above').first);
    await tester.pump(const Duration(milliseconds: 400));

    final afterAbove = await db.select(db.nodes).get();
    final kids = afterAbove.where((n) => n.parentId == step.id).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    expect(
      kids.map((n) => n.title),
      ['Child', 'New item', 'Alpha', 'Beta'],
    );

    await unmountApp(tester, db);
  });

  testWidgets('diagram tap restores tree focus and ignores text editing keys',
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    await repo.create(title: 'Alpha', type: NodeType.goal);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tree').last);
    await tester.pumpAndSettle();

    // Tap card -> edit title in detail panel (text field gets focus).
    await tester.tap(find.text('Alpha'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(TextField, 'Alpha'));
    await tester.pump(const Duration(milliseconds: 200));

    // Pressing Enter while editing title must not add a sibling.
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 300));
    expect(await db.select(db.nodes).get(), hasLength(1));

    // Tapping diagram card restores tree focus so Enter adds a sibling.
    await tester.tap(find.text('Alpha').first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 300));
    expect(await db.select(db.nodes).get(), hasLength(2));

    await unmountApp(tester, db);
  });

  testWidgets('narrow detail sheet follows newly added child and focuses title',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    await repo.create(title: 'Goal', type: NodeType.goal);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tree').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Goal'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.byTooltip('Add child'));
    await tester.pump(const Duration(milliseconds: 400));

    final editable = find.descendant(
      of: find.widgetWithText(TextField, 'New item'),
      matching: find.byType(EditableText),
    );
    expect(editable, findsOneWidget);
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);

    await unmountApp(tester, db);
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

  testWidgets('selected diagram card border differs from in-progress accent',
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final goal = await repo.create(title: 'Active Goal', type: NodeType.goal);
    final child = await repo.create(
      title: 'Working',
      parentId: goal.id,
      dueDate: DateTime.now(),
    );
    await repo.setStatus(child.id, NodeStatus.inProgress);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tree').last);
    await tester.pumpAndSettle();

    // Unselected card has radius 12 and in-progress terracotta border.
    final cardFinder = find.ancestor(
      of: find.text('Active Goal'),
      matching: find.byType(Material),
    ).first;
    final unselectedShape =
        tester.widget<Material>(cardFinder).shape! as RoundedRectangleBorder;
    expect(unselectedShape.borderRadius, BorderRadius.circular(12));
    expect(unselectedShape.side.color, AppColors.light.accent);

    // Selecting it changes the border away from accent so it stands out.
    await tester.tap(find.text('Active Goal'));
    await tester.pump(const Duration(milliseconds: 300));
    final selectedShape =
        tester.widget<Material>(cardFinder).shape! as RoundedRectangleBorder;
    expect(selectedShape.side.color, AppColors.light.text);
    expect(selectedShape.side.width, 2.0);
    expect(find.text('Today'), findsWidgets);

    await unmountApp(tester, db);
  });
}
