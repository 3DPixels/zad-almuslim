import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  String _currentTimezone = 'UTC';
  String get currentTimezone => _currentTimezone;

  bool _isRequestingPermissions = false;

  /// Refreshes [tz.local] from the OS timezone so travel or OEM aliases never
  /// crash startup or leave stale schedule offsets.
  Future<String> refreshLocalTimezone() async {
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      final location = tz.getLocation(tzInfo.identifier);
      tz.setLocalLocation(location);
      _currentTimezone = location.name;
    } catch (_) {
      final utc = tz.getLocation('UTC');
      tz.setLocalLocation(utc);
      _currentTimezone = utc.name;
    }
    return _currentTimezone;
  }

  // Initialize the notification service
  Future<void> init() async {
    tz.initializeTimeZones();
    await refreshLocalTimezone();

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@drawable/ic_notification');
    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
    );

    await _plugin.initialize(settings: settings);
  }

  /// Quietly checks if BOTH notification and exact alarm permissions are granted without prompting dialogs.
  Future<bool> checkPermissions() async {
    final androidImplementation = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    if (androidImplementation != null) {
      // Check standard notification permission
      final notificationsEnabled =
          await androidImplementation.areNotificationsEnabled() ?? false;

      // Also check if SCHEDULE_EXACT_ALARM is granted
      final exactAlarmsEnabled =
          await androidImplementation.canScheduleExactNotifications() ?? false;

      // Both must be true for exact scheduled notifications to work
      return notificationsEnabled && exactAlarmsEnabled;
    }
    return false;
  }

  /// Prompts the user with the system notification dialog, then redirects to the
  /// system "Alarms & reminders" settings page if exact alarms are not yet allowed.
  Future<bool> requestPermissions() async {
    if (_isRequestingPermissions) return false;
    _isRequestingPermissions = true;

    try {
      final androidImplementation = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      if (androidImplementation != null) {
        // 1. Request standard POST_NOTIFICATIONS permission first
        final notifResult =
            await androidImplementation.requestNotificationsPermission() ??
            false;
        if (!notifResult) return false;

        // 2. Check if SCHEDULE_EXACT_ALARM is already allowed
        bool exactAlarmResult =
            await androidImplementation.canScheduleExactNotifications() ??
            false;

        // 3. If not allowed, open the system Settings page for Alarms & Reminders
        if (!exactAlarmResult) {
          exactAlarmResult =
              await androidImplementation.requestExactAlarmsPermission() ??
              false;
        }

        return notifResult && exactAlarmResult;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      _isRequestingPermissions = false;
    }
  }

  Future<void> cancel(int id) async => await _plugin.cancel(id: id);

  Future<void> cancelRange(int startId, int endId) async {
    for (int i = startId; i <= endId; i++) {
      await _plugin.cancel(id: i);
    }
  }

  Future<void> scheduleZoned({
    String? title,
    String? body,
    required int id,
    required DateTime time,
  }) async {
    if (time.isBefore(DateTime.now())) return;

    final tzTime = tz.TZDateTime.from(time, tz.local);
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'prayer_channel',
        'مواقيت الصلاة و اذكار يومية',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.event,
      ),
    );

    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tzTime,
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } on PlatformException catch (e) {
      // Fallback to inexact alarm if exact alarm permission was revoked mid-session
      if (e.code == 'exact_alarms_not_permitted') {
        await _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: tzTime,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } else {
        rethrow;
      }
    }
  }

  Future<void> scheduleRepeating({
    String? title,
    String? body,
    required int id,
  }) async {
    await _plugin.periodicallyShow(
      id: id,
      title: title,
      body: body,
      repeatInterval: RepeatInterval.hourly,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'hourly_azkar',
          'أذكار متكررة',
          groupKey: 'dalil_almuslim_group',
          category: AndroidNotificationCategory.reminder,
          playSound: false,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexact,
    );
  }

  Future<void> showNotification() async {
    await _plugin.show(
      id: 0,
      title: 'title',
      body: 'body',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'hourly_azkar',
          'أذكار متكررة',
          groupKey: 'dalil_almuslim_group',
          category: AndroidNotificationCategory.reminder,
          playSound: false,
        ),
      ),
    );
  }
}
