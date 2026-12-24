import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'logic/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final container = ProviderContainer();

  // Restore the persisted appearance choice before the first frame, and
  // prepare due-date reminders (no-op where notifications are unsupported).
  await container.read(themeModeProvider.notifier).restore();
  await container.read(reminderServiceProvider).init();

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const PlanidApp(),
    ),
  );
}
