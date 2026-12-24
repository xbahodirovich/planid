import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../logic/dates.dart';
import '../../data/model/node.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Short due label: "Today" or "24 Dec".
String dueLabel(DateTime due) {
  final d = dateOnly(due);
  if (isSameDay(d, dateOnly(DateTime.now()))) return 'Today';
  return '${d.day} ${_months[d.month - 1]}';
}

/// Due label color: error when overdue, accent today, muted otherwise.
Color dueColor(BuildContext context, DateTime due) {
  final colors = context.colors;
  if (isBefore(due, DateTime.now())) {
    return Theme.of(context).colorScheme.error;
  }
  if (isSameDay(due, DateTime.now())) return colors.accent;
  return colors.muted;
}

/// Status dot: hollow (todo), dotted center (in progress), filled (done).
class StatusDot extends StatelessWidget {
  const StatusDot({super.key, required this.status, this.size = 18});

  final NodeStatus status;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = status == NodeStatus.todo ? colors.muted : colors.text;
    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        color: status == NodeStatus.done ? color : Colors.transparent,
        shape: CircleBorder(side: BorderSide(color: color, width: 1.5)),
      ),
      child: status == NodeStatus.inProgress
          ? Center(
              child: Container(
                width: size * 0.34,
                height: size * 0.34,
                decoration: ShapeDecoration(
                  color: color,
                  shape: const CircleBorder(),
                ),
              ),
            )
          : null,
    );
  }
}
