import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart' hide isSameDay;

import '../../core/layout.dart';
import '../../core/theme/app_colors.dart';
import '../../data/database/database.dart';
import '../../data/model/node.dart';
import '../../logic/dates.dart';
import '../../logic/providers.dart';
import '../detail/detail_panel.dart';
import '../shared/create_dialog.dart';

/// Month and week calendar. Tapping a day shows its items below and offers
/// to add one due that day.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime _focusedDay = dateOnly(DateTime.now());
  DateTime _selectedDay = dateOnly(DateTime.now());
  CalendarFormat _format = CalendarFormat.month;

  @override
  Widget build(BuildContext context) {
    final nodesAsync = ref.watch(allNodesProvider);
    final colors = context.colors;

    return ContentBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Calendar', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: Layout.s6),
          Expanded(
            child: nodesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
                child: Text(
                  'Something went wrong while loading your items.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              data: (nodes) {
                if (nodes.isEmpty) {
                  return _emptyState(context);
                }
                return SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _calendar(nodes, colors),
                      const SizedBox(height: Layout.s5),
                      _daySection(nodes, colors),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Nothing scheduled yet.',
            style: Theme.of(context)
                .textTheme
                .bodyLarge
                ?.copyWith(color: context.colors.muted),
          ),
          const SizedBox(height: Layout.s4),
          FilledButton(
            onPressed: () => createItemViaDialog(context, ref),
            child: const Text('Plan something'),
          ),
        ],
      ),
    );
  }

  Map<DateTime, List<Node>> _eventsByDay(List<Node> nodes) {
    final map = <DateTime, List<Node>>{};
    for (final node in nodes) {
      if (node.dueDate == null) continue;
      final key = dateOnly(node.dueDate!);
      map.putIfAbsent(key, () => []).add(node);
    }
    return map;
  }

  Widget _calendar(List<Node> nodes, AppColors colors) {
    final events = _eventsByDay(nodes);
    return Container(
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Layout.radiusCard),
          side: BorderSide(color: colors.border),
        ),
      ),
      padding: const EdgeInsets.all(Layout.s2),
      child: TableCalendar<Node>(
        firstDay: DateTime(2000),
        lastDay: DateTime(2100),
        focusedDay: _focusedDay,
        selectedDayPredicate: (day) => isSameDay(day, _selectedDay),
        calendarFormat: _format,
        availableCalendarFormats: const {
          CalendarFormat.month: 'Month',
          CalendarFormat.week: 'Week',
        },
        onFormatChanged: (format) {
          if (format == _format) return;
          setState(() => _format = format);
        },
        onPageChanged: (focused) => _focusedDay = focused,
        eventLoader: (day) => events[dateOnly(day)] ?? const <Node>[],
        onDaySelected: (selected, focused) {
          setState(() {
            _selectedDay = dateOnly(selected);
            _focusedDay = focused;
          });
        },
        startingDayOfWeek: StartingDayOfWeek.monday,
        availableGestures: AvailableGestures.horizontalSwipe,
        headerStyle: HeaderStyle(
          titleCentered: false,
          formatButtonVisible: true,
          formatButtonShowsNext: false,
          titleTextStyle:
              Theme.of(context).textTheme.titleLarge ?? const TextStyle(),
          formatButtonTextStyle:
              Theme.of(context).textTheme.labelMedium ?? const TextStyle(),
          leftChevronIcon: Icon(Icons.chevron_left, color: colors.muted),
          rightChevronIcon: Icon(Icons.chevron_right, color: colors.muted),
        ),
        daysOfWeekStyle: DaysOfWeekStyle(
          weekdayStyle: Theme.of(context).textTheme.labelMedium!,
          weekendStyle: Theme.of(context).textTheme.labelMedium!,
        ),
        calendarStyle: CalendarStyle(
          outsideDaysVisible: false,
          defaultTextStyle: Theme.of(context).textTheme.bodyMedium!,
          weekendTextStyle: Theme.of(context).textTheme.bodyMedium!,
          todayTextStyle: Theme.of(context)
              .textTheme
              .bodyMedium!
              .copyWith(color: colors.accent, fontWeight: FontWeight.w600),
          todayDecoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: colors.accent),
          ),
          selectedTextStyle: Theme.of(context)
              .textTheme
              .bodyMedium!
              .copyWith(
                color: Theme.of(context).colorScheme.onPrimary,
                fontWeight: FontWeight.w600,
              ),
          selectedDecoration: BoxDecoration(
            color: colors.accent,
            shape: BoxShape.circle,
          ),
          markersMaxCount: 1,
        ),
        calendarBuilders: CalendarBuilders(
          markerBuilder: (context, day, events) {
            if (events.isEmpty) return null;
            return Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: 5,
                height: 5,
                margin: const EdgeInsets.only(bottom: 3),
                decoration: ShapeDecoration(
                  color: colors.accent,
                  shape: const CircleBorder(),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _daySection(List<Node> nodes, AppColors colors) {
    final dueToday = nodes
        .where((n) => n.dueDate != null && isSameDay(n.dueDate!, _selectedDay))
        .toList();
    final dateFormat = DateFormat('d MMMM y');

    return Container(
      padding: const EdgeInsets.all(Layout.s4),
      decoration: ShapeDecoration(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Layout.radiusCard),
          side: BorderSide(color: colors.border),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  dateFormat.format(_selectedDay),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton.icon(
                onPressed: () => createItemViaDialog(
                  context,
                  ref,
                  dueDate: _selectedDay,
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          const SizedBox(height: Layout.s2),
          if (dueToday.isEmpty)
            Text(
              'Nothing due on this day.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            for (final node in dueToday)
              Padding(
                padding: const EdgeInsets.only(bottom: Layout.s1),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: Icon(
                    node.status == NodeStatus.done
                        ? Icons.check_circle_outline
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: node.status == NodeStatus.done
                        ? colors.muted
                        : colors.text,
                  ),
                  title: Text(
                    node.title,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: node.status == NodeStatus.done
                              ? colors.muted
                              : colors.text,
                        ),
                  ),
                  onTap: () => openNodeDetail(context, ref, node.id),
                ),
              ),
        ],
      ),
    );
  }
}
