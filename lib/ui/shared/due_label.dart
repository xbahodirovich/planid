import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../logic/dates.dart';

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

/// Due label color: deepRed when overdue, accent today, muted otherwise.
Color dueColor(BuildContext context, DateTime due) {
  final colors = context.colors;
  if (isBefore(due, DateTime.now())) {
    return colors.deepRed;
  }
  if (isSameDay(due, DateTime.now())) return colors.accent;
  return colors.muted;
}
