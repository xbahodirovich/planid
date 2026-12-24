import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// [Draggable] with a mouse, [LongPressDraggable] on touch so vertical
/// scrolling keeps working on phones. Uses the pointer anchor strategy so
/// drag details always report the finger/pointer position.
class AdaptiveDraggable<T extends Object> extends StatelessWidget {
  const AdaptiveDraggable({
    super.key,
    required this.data,
    required this.feedback,
    this.childWhenDragging,
    required this.child,
  });

  final T data;
  final Widget feedback;
  final Widget? childWhenDragging;
  final Widget child;

  static bool get _usesMouse {
    return const {
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    }.contains(defaultTargetPlatform);
  }

  @override
  Widget build(BuildContext context) {
    if (_usesMouse) {
      return Draggable<T>(
        data: data,
        feedback: feedback,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        childWhenDragging: childWhenDragging,
        child: child,
      );
    }
    return LongPressDraggable<T>(
      data: data,
      feedback: feedback,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      childWhenDragging: childWhenDragging,
      child: child,
    );
  }
}
