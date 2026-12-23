import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'ui/shell/app_shell.dart';

class PlanidApp extends StatelessWidget {
  const PlanidApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Planid',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: const AppShell(),
    );
  }
}
