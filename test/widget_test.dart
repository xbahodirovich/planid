import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:planid/app.dart';
import 'package:planid/data/database/database.dart';
import 'package:planid/logic/providers.dart';

ProviderScope _app(AppDatabase db) {
  return ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: const PlanidApp(),
  );
}

/// Unmounts the app and drains drift's stream-close chain: each cancelled
/// stream query defers cleanup with a zero-duration timer, and db.close()
/// awaits them all. Pumps run the timers fake-async needs.
Future<void> _unmount(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
  await db.close();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('shell renders Today with the sidebar on wide windows',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_app(db));
    await tester.pumpAndSettle();

    expect(find.text('Planid'), findsOneWidget);
    expect(find.text('Today'), findsWidgets); // screen title + sidebar item
    expect(find.text('Nothing due today. Enjoy the calm.'), findsOneWidget);
    expect(find.text('Select an item to see its details.'), findsOneWidget);

    await _unmount(tester, db);
  });

  testWidgets('shell uses the bottom bar on narrow windows', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_app(db));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Calendar'), findsWidgets); // bottom bar destination

    await _unmount(tester, db);
  });
}
