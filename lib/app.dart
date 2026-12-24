import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'logic/providers.dart';
import 'ui/shell/app_shell.dart';

class PlanidApp extends ConsumerWidget {
  const PlanidApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final headingFont = ref.watch(headingFontProvider);
    return MaterialApp(
      title: 'Planid',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(headingFont: headingFont),
      darkTheme: AppTheme.dark(headingFont: headingFont),
      themeMode: ThemeMode.system,
      home: const AppShell(),
    );
  }
}
