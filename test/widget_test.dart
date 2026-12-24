import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/pump_app.dart';

void main() {
  testWidgets('shell renders Today with the sidebar on wide windows',
      (tester) async {
    useDesktopWindow(tester);
    final db = createTestDatabase();
    addTearDown(db.close);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();

    expect(find.text('Planid'), findsOneWidget);
    expect(find.text('Today'), findsWidgets); // screen title + sidebar item
    expect(find.text('Nothing due today. Enjoy the calm.'), findsOneWidget);
    expect(find.text('Select an item to see its details.'), findsOneWidget);

    await unmountApp(tester, db);
  });

  testWidgets('shell uses the bottom bar on narrow windows', (tester) async {
    final db = createTestDatabase();
    addTearDown(db.close);

    await tester.pumpWidget(appWith(db));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Calendar'), findsWidgets); // bottom bar destination

    await unmountApp(tester, db);
  });
}
