import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../utils/enums.dart';

/// Wraps [FlutterLocalNotificationsPlugin] with timezone-aware exact alarm scheduling
/// and Android notification/exact-alarm permission management.
class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  /// Re-entrancy guard preventing overlapping OS permission prompts that would throw
  /// `PlatformException(permissionRequestInProgress)`.
  bool _isRequestingPermissions = false;

  /// Exposes whether an OS permission dialog or Settings intent is currently active,
  /// so lifecycle-resume checks in `SettingsCubit` do not race an in-flight permission prompt.
  bool get isRequestingPermissions => _isRequestingPermissions;

  /// Refreshes [tz.local] from the OS timezone and returns the active IANA identifier,
  /// falling back safely to `'UTC'` if an OEM reports an unrecognized alias.
  ///
  /// Called during [init] on cold start, at the start of [NotificationScheduler.sync],
  /// and before scheduling a 5-second test alert in [SettingsCubit.scheduleTestNotification].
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

  /// Initializes the timezone database, sets [tz.local], and initializes [FlutterLocalNotificationsPlugin].
  ///
  /// Called once from `main()` before `runApp()`.
  Future<void> init() async {
    tz.initializeTimeZones();
    await refreshLocalTimezone();

    const AndroidInitializationSettings androidSettings = AndroidInitializationSettings(
      '@drawable/ic_notification',
    );
    const InitializationSettings settings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(settings: settings);
  }

  /// Quietly checks if BOTH notification (`POST_NOTIFICATIONS` / OS toggle) and exact-alarm
  /// (`SCHEDULE_EXACT_ALARM`) permissions are granted without showing any OS dialog.
  ///
  /// Called on startup in [SettingsCubit._init], on app resume / location settle in
  /// [SettingsCubit.scheduleNotifications], and before scheduling in [SettingsCubit.scheduleTestNotification].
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
  ///
  /// Guarded by [_isRequestingPermissions] so overlapping taps or resume events cannot race it.
  /// Called only when the user taps a notification switch ON in [SettingsCubit._handleNotificationToggle].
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
  ///
  /// Called by [NotificationScheduler._cancelAllScheduledRanges] when clearing prayer (`1000..1045`)
  /// and Azkar (`2000..2014`) alarm slots before re-scheduling or disabling notifications.
  Future<void> cancelRange(int startId, int endId) async {
    for (int i = startId; i <= endId; i++) {
      await _plugin.cancel(id: i);
    }
  }

  /// Maps [PrayerNotificationSound] to its dedicated Android notification channel and raw audio resource
  /// (`null` uses the system default notification sound).
  ///
  /// Called internally by [showImmediate] and [scheduleZoned].
  NotificationDetails _buildNotificationDetails({PrayerNotificationSound? sound}) {
    final effectiveSound = sound ?? PrayerNotificationSound.systemDefault;
    final (channelId, channelName, rawResource) = switch (effectiveSound) {
      PrayerNotificationSound.systemDefault => (
        'prayer_channel',
        'مواقيت الصلاة و اذكار يومية',
        null,
      ),
      PrayerNotificationSound.shortTakbeer => (
        'prayer_channel_adhan_short',
        'مواقيت الصلاة (تكبير قصير)',
        'adhan_short',
      ),
      PrayerNotificationSound.fullAdhan => (
        'prayer_channel_adhan_full',
        'مواقيت الصلاة (أذان كامل)',
        'adhan',
      ),
    };

    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.reminder,
        playSound: true,
        sound: rawResource == null ? null : RawResourceAndroidNotificationSound(rawResource),
      ),
    );
  }

  /// Immediately displays a notification under [id].
  ///
  /// Defaults to [PrayerNotificationSound.systemDefault] when [sound] is omitted or `null`.
  /// Exposed as a utility for immediate alerts (not used by the 7-day background scheduler).
  Future<void> showImmediate({
    String? title,
    String? body,
    required int id,
    PrayerNotificationSound? sound,
  }) async {
    final details = _buildNotificationDetails(sound: sound);
    await _plugin.show(id: id, title: title, body: body, notificationDetails: details);
  }

  /// Schedules a single notification for future local [time] under [id] using `exactAllowWhileIdle`,
  /// falling back to `inexactAllowWhileIdle` if `exact_alarms_not_permitted` is thrown.
  ///
  /// Defaults to [PrayerNotificationSound.systemDefault] when [sound] is omitted or `null`.
  /// Called by [NotificationScheduler.sync] for the 7-day prayer/Azkar batch and by
  /// [SettingsCubit.scheduleTestNotification] for the 5-second test alert (`id: 9999`).
  Future<void> scheduleZoned({
    String? title,
    String? body,
    required int id,
    required DateTime time,
    PrayerNotificationSound? sound,
  }) async {
    // Guard against scheduling timestamps already in the past.
    if (time.isBefore(DateTime.now())) return;

    final tzTime = tz.TZDateTime.from(time, tz.local);
    final details = _buildNotificationDetails(sound: sound);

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
