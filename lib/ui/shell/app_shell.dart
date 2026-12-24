import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/layout.dart';
import '../../core/motion.dart';
import '../../core/shortcuts.dart';
import '../../core/theme/app_colors.dart';
import '../../logic/providers.dart';
import '../board/board_screen.dart';
import '../calendar/calendar_screen.dart';
import '../detail/detail_panel.dart';
import '../recent/recent_screen.dart';
import '../shared/create_dialog.dart';
import '../today/today_screen.dart';
import '../tree/tree_screen.dart';

/// Wide screens: sidebar + content. Narrow screens: content, bottom bar,
/// and a floating new-item button.
class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(screenIndexProvider);
    const screens = [
      TodayScreen(),
      TreeScreen(),
      BoardScreen(),
      CalendarScreen(),
      RecentScreen(),
    ];

    void select(int i) => ref.read(screenIndexProvider.notifier).select(i);
    void newItem() {
      // On Today: the quick-capture field takes focus (fast task path).
      // Elsewhere: the create dialog, which includes the type chooser.
      if (ref.read(screenIndexProvider) == 0) {
        ref.read(quickCaptureFocusTickProvider.notifier).bump();
      } else {
        createItemViaDialog(context, ref);
      }
    }

    return CallbackShortcuts(
      bindings: {
        AppShortcuts.newItem: newItem,
        for (var i = 0; i < screens.length; i++)
          AppShortcuts.screen(i): () => select(i),
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= Layout.sidebarBreakpoint;
            final content = _content(context, screens[index], index);

            return Scaffold(
              body: wide
                  ? Row(
                      children: [
                        _Sidebar(
                          selectedIndex: index,
                          onSelect: select,
                          onNewItem: newItem,
                        ),
                        const VerticalDivider(width: 1, thickness: 1),
                        Expanded(child: content),
                        const VerticalDivider(width: 1, thickness: 1),
                        const DetailPanel(),
                      ],
                    )
                  : content,
              bottomNavigationBar:
                  wide ? null : _BottomBar(selectedIndex: index, onSelect: select),
              floatingActionButton: wide
                  ? null
                  : FloatingActionButton(
                      onPressed: newItem,
                      child: const Icon(Icons.add),
                    ),
            );
          },
        ),
      ),
    );
  }

  Widget _content(BuildContext context, Widget screen, int index) {
    return SafeArea(
      child: AnimatedSwitcher(
        duration: Motion.of(context, Motion.fast),
        switchInCurve: Motion.curve,
        switchOutCurve: Motion.curve,
        child: KeyedSubtree(key: ValueKey(index), child: screen),
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.selectedIndex,
    required this.onSelect,
    required this.onNewItem,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onNewItem;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      width: 232,
      decoration: BoxDecoration(
        color: colors.background,
        border: Border(right: BorderSide(color: colors.border)),
      ),
      padding: const EdgeInsets.all(Layout.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: Layout.s2, top: Layout.s2),
            child: Text('Planid', style: Theme.of(context).textTheme.headlineSmall),
          ),
          const SizedBox(height: Layout.s4),
          FilledButton.icon(
            onPressed: onNewItem,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('New item'),
          ),
          const SizedBox(height: Layout.s5),
          _NavItem(
            icon: Icons.today_outlined,
            label: 'Today',
            selected: selectedIndex == 0,
            onTap: () => onSelect(0),
          ),
          _NavItem(
            icon: Icons.account_tree_outlined,
            label: 'Tree',
            selected: selectedIndex == 1,
            onTap: () => onSelect(1),
          ),
          _NavItem(
            icon: Icons.view_kanban_outlined,
            label: 'Board',
            selected: selectedIndex == 2,
            onTap: () => onSelect(2),
          ),
          _NavItem(
            icon: Icons.calendar_today_outlined,
            label: 'Calendar',
            selected: selectedIndex == 3,
            onTap: () => onSelect(3),
          ),
          _NavItem(
            icon: Icons.history,
            label: 'Recent',
            selected: selectedIndex == 4,
            onTap: () => onSelect(4),
          ),
          const Spacer(),
          const _ThemeModeSwitcher(),
        ],
      ),
    );
  }
}

/// Appearance control: cycles system -> light -> dark, persisted.
class _ThemeModeSwitcher extends ConsumerWidget {
  const _ThemeModeSwitcher();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final mode = ref.watch(themeModeProvider);
    final label = switch (mode) {
      ThemeMode.system => 'Appearance: system',
      ThemeMode.light => 'Appearance: light',
      ThemeMode.dark => 'Appearance: dark',
    };
    final icon = switch (mode) {
      ThemeMode.system => Icons.brightness_auto_outlined,
      ThemeMode.light => Icons.light_mode_outlined,
      ThemeMode.dark => Icons.dark_mode_outlined,
    };

    return InkWell(
      onTap: () => ref.read(themeModeProvider.notifier).cycle(),
      borderRadius: BorderRadius.circular(Layout.radiusButton),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: Layout.s3,
          vertical: Layout.s2,
        ),
        decoration: ShapeDecoration(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Layout.radiusButton),
            side: BorderSide(color: colors.border),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: colors.muted),
            const SizedBox(width: Layout.s2),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .labelMedium
                    ?.copyWith(color: colors.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final foreground = selected ? colors.text : colors.muted;

    return Padding(
      padding: const EdgeInsets.only(bottom: Layout.s1),
      child: Material(
        color: selected ? colors.surface : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Layout.radiusButton),
          side: BorderSide(color: selected ? colors.border : Colors.transparent),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Layout.radiusButton),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Layout.s3,
              vertical: Layout.s3,
            ),
            child: Row(
              children: [
                Icon(icon, size: 20, color: foreground),
                const SizedBox(width: Layout.s3),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: foreground,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.selectedIndex, required this.onSelect});

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onSelect,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.today_outlined),
          selectedIcon: Icon(Icons.today),
          label: 'Today',
        ),
        NavigationDestination(
          icon: Icon(Icons.account_tree_outlined),
          selectedIcon: Icon(Icons.account_tree),
          label: 'Tree',
        ),
        NavigationDestination(
          icon: Icon(Icons.view_kanban_outlined),
          selectedIcon: Icon(Icons.view_kanban),
          label: 'Board',
        ),
        NavigationDestination(
          icon: Icon(Icons.calendar_today_outlined),
          selectedIcon: Icon(Icons.calendar_today),
          label: 'Calendar',
        ),
        NavigationDestination(
          icon: Icon(Icons.history),
          selectedIcon: Icon(Icons.history),
          label: 'Recent',
        ),
      ],
    );
  }
}
