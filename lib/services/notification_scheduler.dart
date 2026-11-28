import 'dart:async';

import 'package:adhan/adhan.dart';
import 'package:geolocator/geolocator.dart';

import '../data/models/schedule_fingerprint.dart';
import '../data/models/user_location.dart';
import '../extensions/date_time_extensions.dart';
import 'adhan_service.dart';
import 'cache_service.dart';
import 'notification_service.dart';

class NotificationScheduler {
  static const int prayerIdStart = 1000;
  static const int prayerIdEnd = 1045;
  static const int azkarIdStart = 2000;
  static const int azkarIdEnd = 2014;
  static const int hourlyAzkarId = 3000;
  static const int scheduleDays = 7;

  final AdhanService _adhanService;
  final NotificationService _notificationService;
  final DateTime Function() _nowProvider;
  final double Function(double, double, double, double) _distanceBetween;

  // Queue that forces all cancel/schedule operations to run one after another.
  // Prevents a user toggle and a GPS refresh from colliding and wiping each other's alarms.
  Future<void> _operationQueue = Future.value();

  NotificationScheduler(
    this._adhanService,
    this._notificationService, {
    DateTime Function()? nowProvider,
    double Function(double, double, double, double)? distanceBetween,
  }) : _nowProvider = nowProvider ?? DateTime.now,
       _distanceBetween = distanceBetween ?? Geolocator.distanceBetween;

  /// Runs [action] only after any previous scheduling/cancelling finishes.
  Future<T> _enqueue<T>(Future<T> Function() action) {
    final completer = Completer<T>();

    // Chain the new action onto whatever is currently at the back of the line
    _operationQueue = _operationQueue.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });

    // Give the caller a Future that completes when *their* specific action finishes
    return completer.future;
  }

  Future<void> _cancelAllScheduledRanges() async {
    await _notificationService.cancelRange(prayerIdStart, prayerIdEnd);
    await _notificationService.cancelRange(azkarIdStart, azkarIdEnd);
  }

  /// Cancels all prayer and morning/night azkar notifications and clears metadata.
  Future<void> cancelAll() => _enqueue(() async {
    await _cancelAllScheduledRanges();
    await CacheService.clearScheduleFingerprint();
  });

  Future<void> cancelHourlyAzkar() =>
      _enqueue(() => _notificationService.cancel(hourlyAzkarId));

  /// Synchronizes the 7-day notification schedule (<=56 notifications) with
  /// the current [location], [selectedMethod], timezone, and toggles.
  /// Called when (App location settle, toggle changes, calculation method change, pull-to-refresh.)
  Future<void> sync({
    required UserLocation?
    location, // to check if new coords require rescheduling
    required CalculationMethod? selectedMethod,
    required bool enablePrayers,
    required bool enableAzkar,
    bool force = false,
  }) {
    return _enqueue(() async {
      // Never schedule without a real resolved/manual location or when both toggles are OFF.
      if (location == null || (!enablePrayers && !enableAzkar)) {
        await _cancelAllScheduledRanges();
        await CacheService.clearScheduleFingerprint();
        return;
      }

      final timezone = await _notificationService.refreshLocalTimezone();
      final effectiveMethod =
          selectedMethod ??
          AdhanService.getAutoMethodForCountry(location.country);
      final now = _nowProvider();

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
          lat: location.latitude,
          lng: location.longitude,
          effectiveMethodName: effectiveMethod.name,
          timezone: timezone,
          prayersEnabled: enablePrayers,
          azkarEnabled: enableAzkar,
          distanceMeters: distance,
        )) {
          return;
        }
      }

      await _cancelAllScheduledRanges();

      int prayerIdCounter = prayerIdStart;
      int azkarIdCounter = azkarIdStart;

      // Use calendar-day construction so DST transitions never duplicate or skip a day.
      for (int i = 0; i < scheduleDays; i++) {
        final date = DateTime(now.year, now.month, now.day + i);
        final prayers = _adhanService.getPrayersForDate(
          location.latitude,
          location.longitude,
          location.country,
          date,
          selectedMethod: selectedMethod,
        );

        if (enablePrayers) {
          final dailyPrayers = [
            ('صلاة الفجر', prayers.fajr),
            ('صلاة الشروق', prayers.sunrise),
            ('صلاة الظهر', prayers.dhuhr),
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
            );
          }
        }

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
        ),
      );
    });
  }
}
