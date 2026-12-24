import '../data/database/database.dart';
import '../data/model/node.dart';
import 'dates.dart';

/// Reminders fire at this local hour on an item's due day.
const reminderHour = 9;

/// When a reminder for [node] should fire, or null when it should not:
/// only future-dated, not-done items with a due date get reminders.
DateTime? reminderTimeFor(Node node, {DateTime? now}) {
  final current = now ?? DateTime.now();
  if (node.status == NodeStatus.done) return null;
  if (node.dueDate == null) return null;
  final due = dateOnly(node.dueDate!);
  final fire = DateTime(due.year, due.month, due.day, reminderHour);
  if (fire.isBefore(current)) return null;
  return fire;
}

/// Stable 31-bit notification id for a node.
int notificationIdFor(Node node) => node.id.hashCode & 0x7fffffff;
