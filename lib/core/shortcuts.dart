import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// App-wide keyboard shortcuts.
///
/// Apple platforms use ⌘ (meta); everything else uses Ctrl.
abstract final class AppShortcuts {
  static bool get _usesMeta {
    return defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Cmd+N / Ctrl+N — new item.
  static SingleActivator get newItem => _withModifier(LogicalKeyboardKey.keyN);

  /// Cmd+1..5 / Ctrl+1..5 — switch screens.
  static SingleActivator screen(int index) {
    final keys = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
    ];
    return _withModifier(keys[index]);
  }

  static SingleActivator _withModifier(LogicalKeyboardKey key) {
    return _usesMeta
        ? SingleActivator(key, meta: true)
        : SingleActivator(key, control: true);
  }
}
