import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/database/database.dart';
import 'reminders.dart';

/// Schedules due-date reminders for Planid items.
///
/// All platform calls are wrapped in try/catch: where the platform channel
/// is unavailable (widget tests, unsupported platforms) the service is a
/// silent no-op instead of breaking the app.
class ReminderService {
  ReminderService();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  AndroidNotificationDetails get _androidDetails =>
      const AndroidNotificationDetails(
        'reminders',
        'Due-date reminders',
        channelDescription: 'Reminders for items due today',
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      );

  NotificationDetails get _details => NotificationDetails(
        android: _androidDetails,
        iOS: const DarwinNotificationDetails(),
        macOS: const DarwinNotificationDetails(),
      );

  Future<void> init() async {
    if (_initialized) return;
    try {
      tzdata.initializeTimeZones();
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));

      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          macOS: DarwinInitializationSettings(
            requestAlertPermission: true,
            requestBadgePermission: true,
            requestSoundPermission: false,
          ),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: true,
            requestBadgePermission: true,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (_) {},
      );

      // Android 13+ runtime permission.
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();

      _initialized = true;
    } catch (error) {
      debugPrint('ReminderService init skipped: $error');
    }
  }

  /// Reconciles scheduled reminders with [nodes]:
  /// every future-dated, not-done item with a due date gets a reminder at
  /// [reminderHour] local time on its due day; everything else is cleared.
  Future<void> sync(List<Node> nodes) async {
    if (!_initialized) return;
    try {
      await _plugin.cancelAll();
      final now = DateTime.now();
      for (final node in nodes) {
        final fire = reminderTimeFor(node, now: now);
        if (fire == null) continue;
        await _plugin.zonedSchedule(
          id: notificationIdFor(node),
          title: 'Due today: ${node.title}',
          body: node.notes.isEmpty ? null : node.notes,
          scheduledDate: tz.TZDateTime.from(fire, tz.local),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexact,
        );
      }
    } catch (error) {
      debugPrint('ReminderService sync skipped: $error');
    }
  }
}
