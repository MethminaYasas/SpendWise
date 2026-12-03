import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    tz.initializeTimeZones();

    final timezoneInfo = await FlutterTimezone.getLocalTimezone();

    tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const settings = InitializationSettings(android: androidSettings);

    await _notifications.initialize(settings: settings);

    await _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
  }

  // Show an immediate notification.
  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'spendwise_notifications',
        'SpendWise Notifications',
        channelDescription: 'Reminders and budget alerts',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    await _notifications.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: details,
    );
  }

  // Test notification.
  Future<void> showTestNotification() async {
    await showNotification(
      id: 1,
      title: 'SpendWise',
      body: 'Your notifications are working!',
    );
  }

  // Schedule a daily reminder at 8:00 PM.
  Future<void> scheduleDailyReminder() async {
    await cancelDailyReminder();

    await _notifications.zonedSchedule(
      id: 2,
      title: 'Daily Expense Reminder',
      body: 'Remember to record your expenses today.',
      scheduledDate: _nextReminderTime(),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reminders',
          'Daily Reminders',
          channelDescription: 'Daily expense reminders',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  // Calculate the next 8:00 PM.
  tz.TZDateTime _nextReminderTime() {
    final now = tz.TZDateTime.now(tz.local);

    var scheduledDate = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      20,
      0,
    );

    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }

    return scheduledDate;
  }

  // Cancel the daily reminder.
  Future<void> cancelDailyReminder() async {
    await _notifications.cancel(id: 2);
  }

  // Check whether the daily reminder is scheduled.
  Future<bool> isDailyReminderScheduled() async {
    final pendingNotifications = await _notifications
        .pendingNotificationRequests();

    return pendingNotifications.any((notification) => notification.id == 2);
  }

  // Enable or disable the daily reminder.
  Future<void> setDailyReminderEnabled(bool enabled) async {
    if (enabled) {
      await scheduleDailyReminder();
    } else {
      await cancelDailyReminder();
    }
  }
}
