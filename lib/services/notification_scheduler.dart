import 'dart:async';

import 'package:adhan/adhan.dart';
import 'package:geolocator/geolocator.dart';

import '../data/models/schedule_fingerprint.dart';
import '../data/models/user_location.dart';
import '../extensions/date_time_extensions.dart';
import '../utils/enums.dart';
import 'adhan_service.dart';
import 'cache_service.dart';
import 'notification_service.dart';

/// Serializes and orchestrates 7-day prayer and Azkar notification scheduling
class NotificationScheduler {
  static const int prayerIdStart = 1000;
  static const int prayerIdEnd = 1045;
  static const int azkarIdStart = 2000;
  static const int azkarIdEnd = 2014;
  static const int scheduleDays = 7; // kept at 7 for iOS/OEM alarm limits.

  /// Service used to calculate daily prayer times and resolve auto calculation methods.
  final AdhanService _adhanService;

  /// Platform service that actually schedules and cancels OS notifications.
  final NotificationService _notificationService;
  final DateTime Function() _nowProvider;
  final double Function(double, double, double, double) _distanceBetween;

  /// FIFO tail Future forcing all cancel/schedule operations to execute sequentially
  /// so overlapping toggle changes and GPS refreshes never collide or wipe each other.
  Future<void> _operationQueue = Future.value();

  NotificationScheduler(
    this._adhanService,
    this._notificationService, {
    DateTime Function()? nowProvider,
    double Function(double, double, double, double)? distanceBetween,
  }) : _nowProvider = nowProvider ?? DateTime.now,
       _distanceBetween = distanceBetween ?? Geolocator.distanceBetween;

  /// Queues [action] behind any pending scheduling/cancellation work on [_operationQueue]
  /// and returns its typed result.
  ///
  /// Called by [cancelAll] and [sync] so rapid switch taps, HomePage resume events, and
  /// setting changes always execute sequentially in FIFO order.
  Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();

    _operationQueue = _operationQueue.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });

    return completer.future;
  }

  /// Cancels both the prayer (`1000..1045`) and Azkar (`2000..2014`) notification ID ranges.
  ///
  /// Called inside [_enqueue] by [cancelAll] and [sync] before rebuilding the 7-day schedule.
  Future<void> _cancelAllScheduledRanges() async {
    await _notificationService.cancelRange(prayerIdStart, prayerIdEnd);
    await _notificationService.cancelRange(azkarIdStart, azkarIdEnd);
  }

  /// Cancels all prayer and Azkar alarms and clears the saved [ScheduleFingerprint].
  ///
  /// Called by [SettingsCubit._init] when startup invariants fail and by
  /// [SettingsCubit._disableTogglesAndCancel] when OS permissions are revoked on resume.
  Future<void> cancelAll() => _enqueue(() async {
    await _cancelAllScheduledRanges();
    await CacheService.clearScheduleFingerprint();
  });

  /// Synchronizes the 7-day notification schedule (<=56 notifications) with
  /// the current [location], [selectedMethod], [hijriOffset], timezone, sound, and toggles.
  ///
  /// Skips OS rescheduling if `!force` and `ScheduleFingerprint.isStillValid()` holds.
  /// Called by [SettingsCubit.scheduleNotifications] (on cold start, location settle/refresh,
  /// app resume, and method/offset/sound updates) and [SettingsCubit._handleNotificationToggle] (`force: true`).
  Future<void> sync({
    required UserLocation? location,
    required CalculationMethod? selectedMethod,
    required bool enablePrayers,
    required bool enableAzkar,
    int hijriOffset = 0,
    PrayerNotificationSound prayerSound = PrayerNotificationSound.systemDefault,
    bool force =
        false, // When true, bypasses the ScheduleFingerprint validity check and reschedules immediately.
  }) {
    return _enqueue(() async {
      // 1. Exit and clear everything if no usable location exists or both toggles are OFF.
      if (location == null || (!enablePrayers && !enableAzkar)) {
        await _cancelAllScheduledRanges();
        await CacheService.clearScheduleFingerprint();
        return;
      }

      // 2. Refresh local timezone and resolve the effective calculation method and clock snapshot.
      final timezone = await _notificationService.refreshLocalTimezone();
      final effectiveMethod =
          selectedMethod ?? AdhanService.getAutoMethodForCountry(location.countryCode);
      final now = _nowProvider();

      // 3. Skip rescheduling when !force and the cached ScheduleFingerprint is still valid.
      final existing = CacheService.getScheduleFingerprint();
      if (!force && existing != null) {
        final distance = _distanceBetween(
          existing.latitude,
          existing.longitude,
          location.latitude,
          location.longitude,
        );
        if (existing.isStillValid(
          now: now,
          effectiveMethodName: effectiveMethod.name,
          timezone: timezone,
          prayersEnabled: enablePrayers,
          azkarEnabled: enableAzkar,
          distanceMeters: distance,
          hijriOffset: hijriOffset,
          prayerSoundName: prayerSound.name,
        )) {
          return;
        }
      }

      // 4. Clear both ID ranges before writing the new 7-day batch so no stale alarms survive.
      await _cancelAllScheduledRanges();

      int prayerIdCounter = prayerIdStart;
      int azkarIdCounter = azkarIdStart;

      // 5. Schedule 7 consecutive calendar days (calendar construction prevents DST day duplication/skipping).
      for (int i = 0; i < scheduleDays; i++) {
        final date = DateTime(now.year, now.month, now.day + i);
        final prayers = _adhanService.getPrayersForDate(
          location.latitude,
          location.longitude,
          date,
          countryCode: location.countryCode,
          selectedMethod: selectedMethod,
          hijriOffset: hijriOffset,
        );

        // Schedule the 6 prayer notifications for this day.
        if (enablePrayers) {
          final dhuhrName = date.weekday == DateTime.friday ? 'صلاة الجمعة' : 'صلاة الظهر';
          final dailyPrayers = [
            ('صلاة الفجر', prayers.fajr),
            ('الشروق', prayers.sunrise),
            (dhuhrName, prayers.dhuhr),
            ('صلاة العصر', prayers.asr),
            ('صلاة المغرب', prayers.maghrib),
            ('صلاة العشاء', prayers.isha),
          ];
          for (final (name, time) in dailyPrayers) {
            final id = prayerIdCounter++;
            if (!time.isAfter(now)) continue;
            await _notificationService.scheduleZoned(
              id: id,
              title: name,
              body: 'حان الآن موعد $name | ${time.format12Hour()}',
              time: time,
              sound: time == prayers.sunrise ? PrayerNotificationSound.systemDefault : prayerSound,
            );
          }
        }

        // Schedule morning (Fajr + 10m) and evening (Asr + 10m) Azkar notifications for this day.
        if (enableAzkar) {
          final morningTime = prayers.fajr.add(const Duration(minutes: 10));
          final morningId = azkarIdCounter++;
          if (morningTime.isAfter(now)) {
            await _notificationService.scheduleZoned(
              id: morningId,
              title: 'أذكار الصباح',
              body: 'حان وقت أذكار الصباح',
              time: morningTime,
            );
          }

          final eveningTime = prayers.asr.add(const Duration(minutes: 10));
          final eveningId = azkarIdCounter++;
          if (eveningTime.isAfter(now)) {
            await _notificationService.scheduleZoned(
              id: eveningId,
              title: 'أذكار المساء',
              body: 'حان وقت أذكار المساء',
              time: eveningTime,
            );
          }
        }
      }

      // 6. Persist the new ScheduleFingerprint.
      final lastDay = DateTime(now.year, now.month, now.day + scheduleDays - 1);
      await CacheService.cacheScheduleFingerprint(
        ScheduleFingerprint(
          lastScheduledDate: ScheduleFingerprint.formatCalendarDate(lastDay),
          latitude: location.latitude,
          longitude: location.longitude,
          effectiveMethodName: effectiveMethod.name,
          timezone: timezone,
          prayersEnabled: enablePrayers,
          azkarEnabled: enableAzkar,
          hijriOffset: hijriOffset,
          prayerSoundName: prayerSound.name,
        ),
      );
    });
  }
}
