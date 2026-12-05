import 'dart:async';

import 'package:adhan/adhan.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../data/models/user_location.dart';
import '../../../../services/cache_service.dart';
import '../../../../services/notification_scheduler.dart';
import '../../../../services/notification_service.dart';
import '../../../../utils/enums.dart';

part 'settings_state.dart';

/// Manages notification preference toggles, calculation method persistence,
/// Hijri calendar offset, permission verification, and synchronization with [NotificationScheduler].
class SettingsCubit extends Cubit<SettingsState> {
  /// For coordinating alarm ranges and fingerprint checks.
  final NotificationScheduler _scheduler;

  /// For checking and requesting OS permissions.
  final NotificationService _notificationService;

  /// Signals when `_init()` has finished loading cached settings and checking OS permissions,
  /// so early `scheduleNotifications()` calls never read uninitialized default `false` state.
  final Completer<void> _initCompleter = Completer<void>();

  SettingsCubit(this._scheduler, this._notificationService) : super(const SettingsState()) {
    _init();
  }

  Future<void> _init() async {
    try {
      bool isPrayersOn = CacheService.getPrayerToggle();
      bool isMorningNightOn = CacheService.getMorningNightAzkarToggle();
      final savedMethod = CacheService.getCalculationMethod();
      final savedHijriOffset = CacheService.getHijriOffset();
      final savedPrayerSound = CacheService.getPrayerNotificationSound();

      // Quietly check OS notification + exact-alarm permissions without showing any system dialog.
      final hasPermissions = await _notificationService.checkPermissions();

      // If permissions were revoked outside the app, reset toggles to OFF and cancel pending alarms.
      if (!hasPermissions) {
        if (isPrayersOn) {
          isPrayersOn = false;
          await CacheService.cachePrayerToggle(false);
        }
        if (isMorningNightOn) {
          isMorningNightOn = false;
          await CacheService.cacheMorningNightAzkarToggle(false);
        }
        await _scheduler.cancelAll();
      }

      if (!isClosed) {
        emit(
          SettingsState(
            prayerNotifications: isPrayersOn,
            morningNightAzkarNotifications: isMorningNightOn,
            selectedCalculationMethod: savedMethod,
            hijriOffset: savedHijriOffset,
            prayerNotificationSound: savedPrayerSound,
          ),
        );
      }
    } finally {
      // Unblock any pending scheduleNotifications/toggle calls waiting on startup hydration.
      if (!_initCompleter.isCompleted) {
        _initCompleter.complete();
      }
    }
  }

  /// Synchronizes schedules once a real [location] has settled.
  Future<void> scheduleNotifications({
    required UserLocation? location, // Active resolved/manual location; skipped if null.
    bool force = false, // When true, forces full reschedule bypassing ScheduleFingerprint.
  }) async {
    // Wait until startup hydration completes before reading state toggles, method, or offset.
    await _initCompleter.future;
    if (location == null) return;

    // Skip quietly if OS notification/exact-alarm permissions are not granted.
    final hasPermissions = await _notificationService.checkPermissions();
    if (!hasPermissions) return;

    // Delegate 7-day scheduling (or fingerprint skip) to the serialized scheduler.
    await _scheduler.sync(
      location: location,
      selectedMethod: state.selectedCalculationMethod,
      enablePrayers: state.prayerNotifications,
      enableAzkar: state.morningNightAzkarNotifications,
      hijriOffset: state.hijriOffset,
      prayerSound: state.prayerNotificationSound,
      force: force,
    );
  }

  /// Toggles daily prayer notifications for [location] (`value` = desired state).
  /// Returns `true` if updated, `false` if blocked (missing [location] or denied permission).
  Future<bool> togglePrayerNotifications(bool value, {required UserLocation? location}) async {
    // Ensure startup initialization has finished before mutating settings.
    await _initCompleter.future;

    if (value) {
      // Enabling requires both a resolved/manual location and granted OS permissions.
      if (location == null) return false;
      final granted = await _notificationService.requestPermissions();
      if (!granted) return false;
    }

    // Update UI state, persist toggle, and force-sync alarms (cancelling prayer alarms if OFF while preserving Azkar if ON).
    if (!isClosed) emit(state.copyWith(prayerNotifications: value));
    await CacheService.cachePrayerToggle(value);
    await _scheduler.sync(
      location: location,
      selectedMethod: state.selectedCalculationMethod,
      enablePrayers: value,
      enableAzkar: state.morningNightAzkarNotifications,
      hijriOffset: state.hijriOffset,
      prayerSound: state.prayerNotificationSound,
      force: true,
    );
    return true;
  }

  /// Toggles morning/evening Azkar notifications for [location] (`value` = desired state).
  /// Returns `true` if updated, `false` if blocked (missing [location] or denied permission).
  Future<bool> toggleMorningNightAzkar(bool value, {required UserLocation? location}) async {
    // Ensure startup initialization has finished before mutating settings.
    await _initCompleter.future;

    if (value) {
      // Enabling requires both a resolved/manual location and granted OS permissions.
      if (location == null) return false;
      final granted = await _notificationService.requestPermissions();
      if (!granted) return false;
    }

    // Update UI state, persist toggle, and force-sync alarms (cancelling Azkar alarms if OFF while preserving prayers if ON).
    if (!isClosed) {
      emit(state.copyWith(morningNightAzkarNotifications: value));
    }
    await CacheService.cacheMorningNightAzkarToggle(value);
    await _scheduler.sync(
      location: location,
      selectedMethod: state.selectedCalculationMethod,
      enablePrayers: state.prayerNotifications,
      enableAzkar: value,
      hijriOffset: state.hijriOffset,
      prayerSound: state.prayerNotificationSound,
      force: true,
    );
    return true;
  }

  /// Persists [method] (`null` = Auto by country), notifies listeners, and reschedules if enabled.
  Future<void> updateCalculationMethod(
    CalculationMethod? method, {
    required UserLocation? location,
  }) async {
    // 1. Wait for startup init and save the chosen method to disk first so listeners read the fresh value.
    await _initCompleter.future;
    await CacheService.cacheCalculationMethod(method);

    // 2. Emit updated SettingsState (triggers HomePage listener to refresh PrayerTimesCubit immediately).
    if (!isClosed) {
      if (method == null) {
        emit(state.copyWith(clearCalculationMethod: true));
      } else {
        emit(state.copyWith(selectedCalculationMethod: method));
      }
    }

    // 3. Force notification rescheduling when a location exists and at least one toggle is ON.
    if (location != null && (state.prayerNotifications || state.morningNightAzkarNotifications)) {
      await scheduleNotifications(location: location, force: true);
    }
  }

  /// Persists [offset] (`-2..+2`), notifies listeners, and reschedules if any notification toggle is ON.
  Future<void> updateHijriOffset(int offset, {required UserLocation? location}) async {
    // 1. Wait for startup init, clamp to supported range (-2..+2), and persist to disk.
    await _initCompleter.future;
    final clamped = offset.clamp(-2, 2);
    await CacheService.cacheHijriOffset(clamped);

    // 2. Emit updated SettingsState so SummaryCard Hijri date and Ramadan Isha recalculate immediately.
    if (!isClosed) {
      emit(state.copyWith(hijriOffset: clamped));
    }

    // 3. Force notification rescheduling when a location exists and at least one toggle is ON.
    if (location != null && (state.prayerNotifications || state.morningNightAzkarNotifications)) {
      await scheduleNotifications(location: location, force: true);
    }
  }

  /// Persists the chosen prayer notification [sound] and reschedules prayer alarms if enabled.
  Future<void> updatePrayerNotificationSound(
    PrayerNotificationSound sound, {
    required UserLocation? location,
  }) async {
    await _initCompleter.future;
    await CacheService.cachePrayerNotificationSound(sound);

    if (!isClosed) {
      emit(state.copyWith(prayerNotificationSound: sound));
    }

    if (location != null && state.prayerNotifications) {
      await scheduleNotifications(location: location, force: true);
    }
  }
}
