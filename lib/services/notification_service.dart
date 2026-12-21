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

  /// LEGACY CLEANUP: Pre-v2.4 Android channels that pointed to deleted `adhan` / `adhan_short` files.
  static const List<String> _legacyChannelIds = [
    'prayer_channel_adhan_short',
    'prayer_channel_adhan_full',
  ];

  /// Initializes timezones, notification plugin, and removes legacy Android channels.
  Future<void> init() async {
    tz.initializeTimeZones();
    await refreshLocalTimezone();

    const AndroidInitializationSettings androidSettings = AndroidInitializationSettings(
      '@drawable/ic_notification',
    );
    const InitializationSettings settings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(settings: settings);
    await _deleteLegacyNotificationChannels();
  }

  /// LEGACY CLEANUP: Deletes deprecated pre-v2.4 notification channels on Android 8+.
  Future<void> _deleteLegacyNotificationChannels() async {
    try {
      final androidImplementation = _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation == null) return;

      for (final channelId in _legacyChannelIds) {
        await androidImplementation.deleteNotificationChannel(channelId: channelId);
      }
    } catch (_) {}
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

  /// Cancels all pending scheduled alarms in a single native call without dismissing
  /// notifications already delivered to the status bar.
  ///
  /// Called by [NotificationScheduler.cancelAll] and [NotificationScheduler.sync] before
  /// rebuilding the 7-day schedule.
  Future<void> cancelAllPendingNotifications() async {
    await _plugin.cancelAllPendingNotifications();
  }

  /// Builds Android [NotificationDetails] for the channel matching [notificationBehaviour] and [reciter].
  NotificationDetails _buildNotificationDetails({
    NotificationBehaviour? notificationBehaviour,
    AdhanReciter reciter = AdhanReciter.naserAlQattamy,
  }) {
    final effectiveBehaviour = notificationBehaviour ?? NotificationBehaviour.systemDefault;
    final rawResource = reciter.rawResourceFor(effectiveBehaviour);

    final (channelId, channelName) = switch (effectiveBehaviour) {
      NotificationBehaviour.systemDefault => (
        'prayer_channel',
        'مواقيت الصلاة و اذكار يومية',
      ),
      NotificationBehaviour.shortTakbeer => (
        'prayer_channel_short_${reciter.channelKey}',
        'مواقيت الصلاة — تكبير قصير (${reciter.label})',
      ),
      NotificationBehaviour.fullAdhan => (
        'prayer_channel_full_${reciter.channelKey}',
        'مواقيت الصلاة — أذان كامل (${reciter.label})',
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

  /// Schedules a single notification at future local [time] under [id], falling back to
  /// inexact scheduling if exact alarms are not permitted.
  Future<void> scheduleZoned({
    String? title,
    String? body,
    required int id,
    required DateTime time,
    NotificationBehaviour? notificationBehaviour,
    AdhanReciter reciter = AdhanReciter.naserAlQattamy,
  }) async {
    // Guard against scheduling timestamps already in the past.
    if (time.isBefore(DateTime.now())) return;

    final tzTime = tz.TZDateTime.from(time, tz.local);
    final details = _buildNotificationDetails(
      notificationBehaviour: notificationBehaviour,
      reciter: reciter,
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
