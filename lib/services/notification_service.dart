import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Local notifications for FR11 (reminders). Everything runs on the device:
/// no server, no push. Android only; scheduling is inexact on purpose, so a
/// reminder can arrive a few minutes late but needs no exact-alarm permission.
class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Goes up by one each time a notification is tapped while the app is
  /// running. MainShell listens and jumps to the Dashboard.
  final openDashboard = ValueNotifier<int>(0);

  // Notification ids. The daily check-in is 7 weekly notifications (one per
  // weekday) so the message rotates even if the app is not opened.
  static const _testId = 1;
  static const _dailyBaseId = 10; // 11..17 = Monday..Sunday

  // shared_preferences keys
  static const _kDailyOn = 'reminders.daily.enabled';
  static const _kDailyHour = 'reminders.daily.hour';
  static const _kDailyMinute = 'reminders.daily.minute';

  static const defaultTime = TimeOfDay(hour: 20, minute: 0);

  static const _lines = [
    'Log your day in 20 seconds.',
    "Tick off today's plan before bed.",
    'Keep the streak alive: check in on your habits.',
    'How did you sleep, move and spend today? Log it.',
    'Two minutes now keeps tomorrow on track.',
    'Small check-ins add up. Log today.',
    'Your insights only know what you log. Check in.',
  ];

  static const _dailyChannel = AndroidNotificationDetails(
    'daily_checkin',
    'Daily check-in',
    channelDescription: 'A daily nudge to log your day',
    importance: Importance.high,
    priority: Priority.high,
    icon: 'ic_notification',
    color: Color(0xFF111418),
  );

  /// Sets up time zones and the plugin, then reschedules saved reminders.
  /// Returns true if the app was launched by tapping a notification.
  Future<bool> init() async {
    if (_ready) return false;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      debugPrint('Time zone lookup failed, using UTC: $e');
    }

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
      onDidReceiveNotificationResponse: (_) => openDashboard.value++,
    );
    _ready = true;

    await rescheduleDaily();
    final launch = await _plugin.getNotificationAppLaunchDetails();
    return launch?.didNotificationLaunchApp ?? false;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  /// Asks for POST_NOTIFICATIONS on Android 13+ (no-op on older versions or
  /// once already granted). Returns whether notifications are allowed.
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    final granted = await _android?.requestNotificationsPermission();
    return granted ?? await areEnabled();
  }

  Future<bool> areEnabled() async =>
      await _android?.areNotificationsEnabled() ?? false;

  // -------------------------------------------------------------------
  // Daily check-in settings
  // -------------------------------------------------------------------

  Future<bool> dailyEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(_kDailyOn) ?? true;

  Future<TimeOfDay> dailyTime() async {
    final p = await SharedPreferences.getInstance();
    return TimeOfDay(
      hour: p.getInt(_kDailyHour) ?? defaultTime.hour,
      minute: p.getInt(_kDailyMinute) ?? defaultTime.minute,
    );
  }

  Future<void> setDaily({required bool enabled, required TimeOfDay time}) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kDailyOn, enabled);
    await p.setInt(_kDailyHour, time.hour);
    await p.setInt(_kDailyMinute, time.minute);
    await rescheduleDaily();
  }

  /// Cancels and re-creates the daily check-in from the saved settings.
  Future<void> rescheduleDaily() async {
    if (!_ready) return;
    for (var d = 1; d <= 7; d++) {
      await _plugin.cancel(id: _dailyBaseId + d);
    }
    if (!await dailyEnabled()) return;
    final t = await dailyTime();
    for (var d = 1; d <= 7; d++) {
      await _plugin.zonedSchedule(
        id: _dailyBaseId + d,
        scheduledDate: _nextWeekday(d, t),
        title: 'LifeMaxxing',
        body: _lines[d - 1],
        notificationDetails: const NotificationDetails(android: _dailyChannel),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        payload: 'dashboard',
      );
    }
  }

  /// Shows a check-in notification right now (for demos and testing).
  Future<void> showTest() async {
    if (!_ready) return;
    await _plugin.show(
      id: _testId,
      title: 'LifeMaxxing',
      body: _lines[DateTime.now().second % _lines.length],
      notificationDetails: const NotificationDetails(android: _dailyChannel),
      payload: 'dashboard',
    );
  }

  // -------------------------------------------------------------------
  // One-off notifications (used by DeadlineReminders)
  // -------------------------------------------------------------------

  static const _deadlineChannel = AndroidNotificationDetails(
    'deadlines',
    'Deadline reminders',
    channelDescription: 'Tasks and assignments that are due soon',
    importance: Importance.high,
    priority: Priority.high,
    icon: 'ic_notification',
    color: Color(0xFF111418),
  );

  /// Schedules a single deadline notification. Times in the past are ignored.
  /// Re-using an [id] replaces the earlier notification.
  Future<void> scheduleDeadline({
    required int id,
    required tz.TZDateTime at,
    required String title,
    required String body,
    required String payload,
  }) async {
    if (!_ready || !at.isAfter(tz.TZDateTime.now(tz.local))) return;
    await _plugin.zonedSchedule(
      id: id,
      scheduledDate: at,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(android: _deadlineChannel),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
  }

  Future<void> cancel(int id) async {
    if (_ready) await _plugin.cancel(id: id);
  }

  /// Scheduled (not yet shown) notifications, keyed by id.
  Future<Map<int, PendingNotificationRequest>> pending() async {
    if (!_ready) return {};
    final list = await _plugin.pendingNotificationRequests();
    return {for (final p in list) p.id: p};
  }

  bool get isReady => _ready;

  /// The next time (strictly in the future) that falls on [weekday] at [t].
  tz.TZDateTime _nextWeekday(int weekday, TimeOfDay t) {
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, t.hour, t.minute);
    while (at.weekday != weekday || !at.isAfter(now)) {
      at = tz.TZDateTime(tz.local, at.year, at.month, at.day + 1, t.hour, t.minute);
    }
    return at;
  }
}
