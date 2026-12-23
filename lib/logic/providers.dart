import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The four main screens, in display order.
enum Screen { today, tree, board, calendar }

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
