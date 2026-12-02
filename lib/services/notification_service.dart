import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Wraps [FlutterLocalNotificationsPlugin] with timezone-aware exact alarm scheduling
/// and Android notification/exact-alarm permission management.
class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  /// Re-entrancy guard preventing overlapping OS permission prompts that would throw
  /// `PlatformException(permissionRequestInProgress)`.
  bool _isRequestingPermissions = false;

  /// Refreshes [tz.local] from the OS timezone and returns the active IANA identifier,
  /// falling back safely to `'UTC'` if an OEM reports an unrecognized alias.
  Future<String> refreshLocalTimezone() async {
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone(); // Native timezone metadata from OS.
      final location = tz.getLocation(tzInfo.identifier); // IANA Location matching OS timezone ID.
      tz.setLocalLocation(location);
      return location.name;
    } catch (_) {
      final utc = tz.getLocation('UTC');
      tz.setLocalLocation(utc);
      return utc.name;
    }
  }

  /// Initializes the timezone database, sets local timezone, and initializes the notification plugin.
  Future<void> init() async {
    tz.initializeTimeZones();
    await refreshLocalTimezone();

    const AndroidInitializationSettings androidSettings = AndroidInitializationSettings(
      '@drawable/ic_notification',
    );
    const InitializationSettings settings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(settings: settings);
  }

  /// Quietly checks if BOTH notification and exact alarm permissions are granted without prompting dialogs.
  Future<bool> checkPermissions() async {
    final androidImplementation = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    if (androidImplementation != null) {
      // Check standard POST_NOTIFICATIONS permission.
      final notificationsEnabled = await androidImplementation.areNotificationsEnabled() ?? false;

      // Check whether SCHEDULE_EXACT_ALARM / exact alarm permission is granted.
      final exactAlarmsEnabled =
          await androidImplementation.canScheduleExactNotifications() ?? false;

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
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

      if (androidImplementation != null) {
        // 1. Request standard POST_NOTIFICATIONS permission first.
        final notifResult = await androidImplementation.requestNotificationsPermission() ?? false;
        if (!notifResult) return false;

        // 2. Check if SCHEDULE_EXACT_ALARM is already allowed.
        bool exactAlarmResult =
            await androidImplementation.canScheduleExactNotifications() ?? false;

        // 3. If not allowed, open the system Settings page for Alarms & Reminders.
        if (!exactAlarmResult) {
          exactAlarmResult = await androidImplementation.requestExactAlarmsPermission() ?? false;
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

  /// Cancels all pending notifications whose IDs fall within `[startId]..[endId]` inclusive.
  Future<void> cancelRange(int startId, int endId) async {
    for (int i = startId; i <= endId; i++) {
      await _plugin.cancel(id: i);
    }
  }

  /// Schedules a single notification for future local [time] under [id].
  Future<void> scheduleZoned({
    String? title,
    String? body,
    required int id,
    required DateTime time,
  }) async {
    // Guard against scheduling timestamps already in the past.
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
}
