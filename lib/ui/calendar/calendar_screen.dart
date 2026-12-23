import 'package:flutter/material.dart';

import '../../core/layout.dart';
import '../shared/empty_state.dart';
import '../shared/feedback.dart';

/// Month and week calendar with day detail. Built in step 5 — for now it
/// shows the empty state.
class CalendarScreen extends StatelessWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ContentBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Calendar', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: Layout.s8),
          Expanded(
            child: EmptyState(
              icon: Icons.calendar_today_outlined,
              message: 'No dated items yet.',
              actionLabel: 'New item',
              onAction: () => showComingSoonSnack(context, 'Quick add'),
            ),
          ),
        ],
      ),
    );
  }
}
