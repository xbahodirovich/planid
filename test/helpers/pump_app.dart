import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:planid/app.dart';
import 'package:planid/data/database/database.dart';
import 'package:planid/logic/providers.dart';

/// In-memory database whose stream queries close synchronously — drift's
/// option for the "Timer is still pending" problem in widget tests.
AppDatabase createTestDatabase() {
  return AppDatabase.forTesting(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
}

/// The app wired to [db].
ProviderScope appWith(AppDatabase db) => ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const PlanidApp(),
    );

/// Unmounts the app and closes the database so no drift timers survive
/// into the test's final timer check.
Future<void> unmountApp(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await db.close();
  await tester.pump();
}

/// Standard wide desktop test window.
void useDesktopWindow(WidgetTester tester) {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}
