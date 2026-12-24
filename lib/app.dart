import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'logic/providers.dart';
import 'ui/shell/app_shell.dart';

class PlanidApp extends ConsumerWidget {
  const PlanidApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    // Keep due-date reminders in sync with the data; no-op in tests.
    ref.listen(allNodesProvider, (_, snapshot) {
      final nodes = snapshot.value;
      if (nodes != null) {
        ref.read(reminderServiceProvider).sync(nodes);
      }
    });

    return MaterialApp(
      title: 'Planid',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: const AppShell(),
    );
  }
}
