import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:planid/data/model/node.dart';
import 'package:planid/data/repositories/node_repository.dart';
import 'package:planid/logic/tree_ops.dart';
import 'helpers/pump_app.dart';

Future<void> _openDiagram(WidgetTester tester) async {
  await tester.tap(find.text('Tree').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('empty canvas drag pans while card drag moves (mouse)',
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final a = await repo.create(title: 'Alpha');
    final b = await repo.create(title: 'Beta');

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await _openDiagram(tester);

    final viewer =
        tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    final controller = viewer.transformationController!;
    final beforePan = controller.value.clone();

    // Drag on empty space below the cards -> pans the canvas.
    final viewerRect = tester.getRect(find.byType(InteractiveViewer));
    await tester.dragFrom(
      Offset(viewerRect.center.dx, viewerRect.bottom - 80),
      const Offset(80, 40),
    );
    await tester.pumpAndSettle();
    expect(controller.value, isNot(equals(beforePan)));

    // Drag Alpha directly onto Beta's center without long-press -> re-parents.
    final from = tester.getCenter(find.text('Alpha'));
    final to = tester.getCenter(find.text('Beta'));
    final gesture = await tester.startGesture(from);
    await gesture.moveTo(to);
    await tester.pump();
    expect(find.byIcon(Icons.subdirectory_arrow_right), findsOneWidget);
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));

    expect((await repo.byId(a.id))!.parentId, b.id);

    await unmountApp(tester, db);
  });

  testWidgets('vertical layout reorders left/right and re-parents on center',
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final goal = await repo.create(title: 'Goal', type: NodeType.goal);
    final a = await repo.create(title: 'One', parentId: goal.id);
    final b = await repo.create(title: 'Two', parentId: goal.id);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await _openDiagram(tester);

    await tester.tap(find.byTooltip('Show subtasks below'));
    await tester.pumpAndSettle();

    // Drag Two to One's left edge -> before One (sibling order).
    final fromB = tester.getCenter(find.text('Two'));
    final rectA = tester.getRect(
      find.ancestor(
        of: find.text('One'),
        matching: find.byType(InkWell),
      ),
    );
    final beforeA = Offset(rectA.left + 6, rectA.center.dy);

    final g = await tester.startGesture(fromB);
    await tester.pump(const Duration(milliseconds: 600));
    await g.moveTo(beforeA);
    await tester.pump();
    expect(find.byIcon(Icons.subdirectory_arrow_right), findsNothing);
    await g.up();
    await tester.pump(const Duration(milliseconds: 300));

    var all = await db.select(db.nodes).get();
    expect(siblingsOf(all, goal.id).map((n) => n.id), [b.id, a.id]);

    // Drag Two onto One's center -> becomes One's child.
    await tester.pump(const Duration(seconds: 7));
    final fromB2 = tester.getCenter(find.text('Two'));
    final toA = tester.getCenter(find.text('One'));
    final g2 = await tester.startGesture(fromB2);
    await tester.pump(const Duration(milliseconds: 600));
    await g2.moveTo(toA);
    await tester.pump();
    expect(find.byIcon(Icons.subdirectory_arrow_right), findsOneWidget);
    await g2.up();
    await tester.pump(const Duration(milliseconds: 300));

    all = await db.select(db.nodes).get();
    expect((await repo.byId(b.id))!.parentId, a.id);

    await unmountApp(tester, db);
  });

  testWidgets('shows before/after/child indicators and undo restores parent & slot',
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final goal = await repo.create(title: 'Goal', type: NodeType.goal);
    final a = await repo.create(title: 'One', parentId: goal.id);
    final b = await repo.create(title: 'Two', parentId: goal.id);
    final c = await repo.create(title: 'Three', parentId: goal.id);
    final other = await repo.create(title: 'Other', type: NodeType.goal);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await _openDiagram(tester);

    // 1. Reorder "Three" before "One" -> [Three, One, Two].
    final fromC = tester.getCenter(find.text('Three'));
    final rectA = tester.getRect(
      find.ancestor(
        of: find.text('One'),
        matching: find.byType(InkWell),
      ),
    );
    final beforeTarget = Offset(rectA.center.dx, rectA.top + 6);

    final g1 = await tester.startGesture(fromC);
    await tester.pump(const Duration(milliseconds: 600));
    await g1.moveTo(beforeTarget);
    await tester.pump();
    // Drop-before indicator renders above "One".
    expect(find.byIcon(Icons.subdirectory_arrow_right), findsNothing);
    expect(find.byIcon(Icons.block), findsNothing);
    await g1.up();
    await tester.pump(const Duration(milliseconds: 300));

    var all = await db.select(db.nodes).get();
    expect(siblingsOf(all, goal.id).map((n) => n.id), [c.id, a.id, b.id]);

    // Undo restores "Three" back to index 2 -> [One, Two, Three].
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Undo'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));
    all = await db.select(db.nodes).get();
    expect(siblingsOf(all, goal.id).map((n) => n.id), [a.id, b.id, c.id]);

    // 2. Move "Two" after "Other" (cross-parent move to root level after Other).
    final fromB = tester.getCenter(find.text('Two'));
    final rectOther = tester.getRect(
      find.ancestor(
        of: find.text('Other'),
        matching: find.byType(InkWell),
      ),
    );
    final afterOther = Offset(rectOther.center.dx, rectOther.bottom - 6);

    final g2 = await tester.startGesture(fromB);
    await tester.pump(const Duration(milliseconds: 600));
    await g2.moveTo(afterOther);
    await tester.pump();
    await g2.up();
    await tester.pump(const Duration(milliseconds: 300));

    all = await db.select(db.nodes).get();
    expect((await repo.byId(b.id))!.parentId, isNull);
    expect(siblingsOf(all, null).map((n) => n.id), [goal.id, other.id, b.id]);

    // Undo restores BOTH old parent (goal) AND old position (index 1: [a, b, c]).
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Undo'), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));

    all = await db.select(db.nodes).get();
    expect((await repo.byId(b.id))!.parentId, goal.id);
    expect(siblingsOf(all, goal.id).map((n) => n.id), [a.id, b.id, c.id]);

    await unmountApp(tester, db);
  });

  testWidgets('highlights invalid descendant targets and rejects drop',
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final parent = await repo.create(title: 'Parent', type: NodeType.goal);
    final child = await repo.create(title: 'Child', parentId: parent.id);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await _openDiagram(tester);

    final from = tester.getCenter(find.text('Parent'));
    final to = tester.getCenter(find.text('Child'));
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(to);
    await tester.pump();

    expect(find.byIcon(Icons.block), findsOneWidget);
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));

    expect((await repo.byId(parent.id))!.parentId, isNull);
    expect((await repo.byId(child.id))!.parentId, parent.id);
    expect(find.textContaining('Moved'), findsNothing);

    await unmountApp(tester, db);
  });

  testWidgets('dropping outside any card cancels with no change',
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final a = await repo.create(title: 'Solo');

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await _openDiagram(tester);

    final from = tester.getCenter(find.text('Solo'));
    final viewerRect = tester.getRect(find.byType(InteractiveViewer));
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(Offset(viewerRect.center.dx, viewerRect.bottom - 60));
    await tester.pump();
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));

    expect((await repo.byId(a.id))!.parentId, isNull);
    expect(find.textContaining('Moved'), findsNothing);

    await unmountApp(tester, db);
  });

  testWidgets('hovering a collapsed parent expands it during drag',
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final parent = await repo.create(title: 'Collapsed', type: NodeType.goal);
    await repo.create(title: 'Hidden kid', parentId: parent.id);
    await repo.create(title: 'Mover');

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await _openDiagram(tester);

    // Collapse parent.
    await tester.tap(find.byIcon(Icons.expand_less));
    await tester.pumpAndSettle();
    expect(find.text('Hidden kid'), findsNothing);

    // Drag Mover over Collapsed's center and hover >= 600ms.
    final from = tester.getCenter(find.text('Mover'));
    final to = tester.getCenter(find.text('Collapsed'));
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(to);
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('Hidden kid'), findsOneWidget);

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));
    await unmountApp(tester, db);
  });

  testWidgets('dragging works accurately when zoomed in and zoomed out',
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    final a = await repo.create(title: 'First');
    final b = await repo.create(title: 'Second');

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await _openDiagram(tester);

    final viewer =
        tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    final controller = viewer.transformationController!;

    // Zoom out to 0.5x and drop First onto Second -> re-parents under Second.
    controller.value = Matrix4.identity()
      ..translateByDouble(120, 120, 0, 1)
      ..scaleByDouble(0.5, 0.5, 1, 1);
    await tester.pump();

    var from = tester.getCenter(find.text('First'));
    var to = tester.getCenter(find.text('Second'));
    var gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(to);
    await tester.pump();
    expect(find.byIcon(Icons.subdirectory_arrow_right), findsOneWidget);
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));
    expect((await repo.byId(a.id))!.parentId, b.id);

    // Zoom in to 1.8x and drag First back before Second (root level).
    controller.value = Matrix4.identity()
      ..translateByDouble(20, 40, 0, 1)
      ..scaleByDouble(1.8, 1.8, 1, 1);
    await tester.pump();

    from = tester.getCenter(find.text('First'));
    final rectB = tester.getRect(
      find.ancestor(
        of: find.text('Second'),
        matching: find.byType(InkWell),
      ),
    );
    final beforeB = Offset(rectB.center.dx, rectB.top + 8);
    gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.moveTo(beforeB);
    await tester.pump();
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 300));

    final all = await db.select(db.nodes).get();
    expect((await repo.byId(a.id))!.parentId, isNull);
    expect(siblingsOf(all, null).map((n) => n.id), [a.id, b.id]);

    await unmountApp(tester, db);
  });

  testWidgets('auto-pans canvas when dragging near viewport edge',
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);
    final repo = NodeRepository(db);
    await repo.create(title: 'EdgeItem');

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();
    await _openDiagram(tester);

    final viewer =
        tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    final controller = viewer.transformationController!;
    final initialTx = controller.value.storage[12];

    final viewerRect = tester.getRect(find.byType(InteractiveViewer));
    final from = tester.getCenter(find.text('EdgeItem'));
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 600));

    // Move inside the right-edge auto-pan band (< 44px from right edge).
    await gesture.moveTo(Offset(viewerRect.right - 12, viewerRect.center.dy));
    await tester.pump(const Duration(milliseconds: 120));

    expect(controller.value.storage[12], lessThan(initialTx));

    await gesture.up();
    await tester.pump(const Duration(milliseconds: 200));
    await unmountApp(tester, db);
  });
}
