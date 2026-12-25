import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/database/database.dart';
import '../data/model/node.dart';
import '../data/repositories/node_repository.dart';
import 'dates.dart';
import 'diagram_layout.dart';
import 'reminder_service.dart';

/// The five main screens, in display order.
enum Screen { today, tree, board, calendar, recent }

/// Index of the currently visible screen.
class ScreenIndexNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void select(int index) {
    if (index < 0 || index >= Screen.values.length) return;
    state = index;
  }
}

final screenIndexProvider =
    NotifierProvider<ScreenIndexNotifier, int>(ScreenIndexNotifier.new);

/// Increments whenever the shell asks Today to focus its quick-capture
/// field (Cmd+N, sidebar "New item", FAB).
class QuickCaptureFocusTickNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state = state + 1;
}

final quickCaptureFocusTickProvider =
    NotifierProvider<QuickCaptureFocusTickNotifier, int>(
  QuickCaptureFocusTickNotifier.new,
);

/// Active theme mode, persisted as an int in shared preferences.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _prefKey = 'themeMode';

  @override
  ThemeMode build() => ThemeMode.system;

  /// Loads the persisted choice; called once during bootstrap.
  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getInt(_prefKey);
    if (saved == null) return;
    if (saved >= 0 && saved < ThemeMode.values.length) {
      state = ThemeMode.values[saved];
    }
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefKey, mode.index);
  }

  /// Cycles system -> light -> dark -> system.
  Future<void> cycle() async {
    final next = switch (state) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    await set(next);
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

/// Ids of tree nodes the user collapsed. Everything else stays expanded,
/// including new nodes.
class TreeExpansionNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void collapse(String id) => state = {...state, id};

  void expand(String id) {
    if (!state.contains(id)) return;
    state = state.where((e) => e != id).toSet();
  }
}

final treeExpansionProvider =
    NotifierProvider<TreeExpansionNotifier, Set<String>>(
  TreeExpansionNotifier.new,
);

/// Diagram growth direction: branches to the right, or subtasks below.
class DiagramOrientationNotifier extends Notifier<DiagramOrientation> {
  @override
  DiagramOrientation build() => DiagramOrientation.horizontal;

  void toggle() {
    state = state == DiagramOrientation.horizontal
        ? DiagramOrientation.vertical
        : DiagramOrientation.horizontal;
  }

  void set(DiagramOrientation orientation) => state = orientation;
}

final diagramOrientationProvider =
    NotifierProvider<DiagramOrientationNotifier, DiagramOrientation>(
  DiagramOrientationNotifier.new,
);

/// Opened database. Tests override this with an in-memory instance.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final nodeRepositoryProvider = Provider<NodeRepository>(
  (ref) => NodeRepository(ref.watch(databaseProvider)),
);

/// Live stream of every node — the single source all screens read from.
final allNodesProvider = StreamProvider<List<Node>>(
  (ref) => ref.watch(nodeRepositoryProvider).watchAll(),
);

/// Id of the node shown in the detail panel / bottom sheet.
class SelectedNodeNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? id) => state = id;
}

final selectedNodeIdProvider =
    NotifierProvider<SelectedNodeNotifier, String?>(SelectedNodeNotifier.new);

/// Node id whose detail title field should receive focus as soon as it
/// renders in the detail panel or bottom sheet.
class PendingTitleFocusNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void request(String id) => state = id;

  void clear(String id) {
    if (state == id) state = null;
  }
}

final pendingTitleFocusIdProvider =
    NotifierProvider<PendingTitleFocusNotifier, String?>(
  PendingTitleFocusNotifier.new,
);

/// Rows of the most recent deletion, kept until Undo is used or replaced.
class UndoNotifier extends Notifier<List<Node>?> {
  @override
  List<Node>? build() => null;

  void stash(List<Node> rows) => state = rows;

  void clear() => state = null;
}

final undoProvider = NotifierProvider<UndoNotifier, List<Node>?>(UndoNotifier.new);

List<Node> _nodes(Ref ref) =>
    ref.watch(allNodesProvider).value ?? const <Node>[];

/// Items due after today and not done, oldest due date first.
final overdueProvider = Provider<List<Node>>((ref) {
  final today = dateOnly(DateTime.now());
  final nodes = _nodes(ref)
      .where((n) =>
          n.dueDate != null &&
          isBefore(n.dueDate!, today) &&
          n.status != NodeStatus.done)
      .toList()
    ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
  return nodes;
});

/// Items due today and not done.
final dueTodayProvider = Provider<List<Node>>((ref) {
  final today = dateOnly(DateTime.now());
  return _nodes(ref)
      .where((n) =>
          n.dueDate != null &&
          isSameDay(n.dueDate!, today) &&
          n.status != NodeStatus.done)
      .toList();
});

/// Items currently in progress.
final inProgressProvider = Provider<List<Node>>((ref) {
  return _nodes(ref)
      .where((n) => n.status == NodeStatus.inProgress)
      .toList();
});

/// Undated root items with status todo — captured without a date.
final inboxProvider = Provider<List<Node>>((ref) {
  return _nodes(ref)
      .where((n) =>
          n.parentId == null &&
          n.dueDate == null &&
          n.status == NodeStatus.todo)
      .toList();
});

/// Items without children — the only things shown on the board.
final leafNodesProvider = Provider<List<Node>>((ref) {
  final nodes = _nodes(ref);
  final parentIds = nodes.map((n) => n.parentId).toSet();
  return nodes.where((n) => !parentIds.contains(n.id)).toList();
});

/// Most recently changed items, newest first.
final recentProvider = Provider<List<Node>>((ref) {
  final nodes = [..._nodes(ref)]
    ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  return nodes.take(50).toList();
});

/// Due-date reminder scheduler. Real platform implementation from main();
/// a no-op everywhere the channel is unavailable (widget tests).
final reminderServiceProvider =
    Provider<ReminderService>((ref) => ReminderService());
