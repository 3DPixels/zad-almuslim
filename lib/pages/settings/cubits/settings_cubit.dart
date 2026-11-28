import 'dart:async';

import 'package:adhan/adhan.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../data/models/user_location.dart';
import '../../../../services/cache_service.dart';
import '../../../../services/notification_scheduler.dart';
import '../../../../services/notification_service.dart';

part 'settings_state.dart';

class SettingsCubit extends Cubit<SettingsState> {
  /// Serialized 7-day notification scheduler coordinating alarm ranges and fingerprint checks.
  final NotificationScheduler _scheduler;

  /// Platform notification/permission wrapper used for checking and requesting OS permissions.
  final NotificationService _notificationService;

  /// Signals when `_init()` has finished loading cached toggles/method and checking OS permissions,
  /// so early `scheduleNotifications()` calls never read uninitialized default `false` state.
  final Completer<void> _initCompleter = Completer<void>();

  SettingsCubit(this._scheduler, this._notificationService)
    : super(const SettingsState()) {
    _init();
  }

  Future<void> _init() async {
    try {
      bool isPrayersOn = CacheService.getPrayerToggle();
      bool isDailyOn = CacheService.getDailyAzkarToggle();
      bool isMorningNightOn = CacheService.getMorningNightAzkarToggle();
      final savedMethod = CacheService.getCalculationMethod();

      // Check silently without displaying an OS permission dialog on startup
      final hasPermissions = await _notificationService.checkPermissions();

      // Fallback: If toggles were saved as ON but OS permissions were revoked, turn toggles OFF
      if (!hasPermissions) {
        if (isPrayersOn) {
          isPrayersOn = false;
          await CacheService.cachePrayerToggle(false);
        }
        if (isDailyOn) {
          isDailyOn = false;
          await CacheService.cacheDailyAzkarToggle(false);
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
            dailyAzkarNotifications: isDailyOn,
            morningNightAzkarNotifications: isMorningNightOn,
            selectedCalculationMethod: savedMethod,
          ),
        );
      }
    } finally {
      if (!_initCompleter.isCompleted) {
        _initCompleter.complete();
      }
    }
  }

  /// Synchronizes schedules once a real [location] has settled.
  /// Pass [force] = `true` to bypass the [ScheduleFingerprint] skip check (e.g., manual refresh or method change).
  Future<void> scheduleNotifications({
    required UserLocation? location,
    bool force = false,
  }) async {
    await _initCompleter.future;
    if (location == null) return;

    final hasPermissions = await _notificationService.checkPermissions();
    if (!hasPermissions) return;

    await _scheduler.sync(
      location: location,
      selectedMethod: state.selectedCalculationMethod,
      enablePrayers: state.prayerNotifications,
      enableAzkar: state.morningNightAzkarNotifications,
      force: force,
    );
  }

  /// Toggles daily prayer notifications for [location] (`value` = desired state).
  /// Returns `true` if the toggle state was updated, `false` if blocked
  /// (missing [location] or denied notification permission).
  Future<bool> togglePrayerNotifications(
    bool value, {
    required UserLocation? location,
  }) async {
    await _initCompleter.future;

    if (value) {
      if (location == null) return false;
      final granted = await _notificationService.requestPermissions();
      if (!granted) return false;

      if (!isClosed) emit(state.copyWith(prayerNotifications: true));
      await CacheService.cachePrayerToggle(true);

      await _scheduler.sync(
        location: location,
        selectedMethod: state.selectedCalculationMethod,
        enablePrayers: true,
        enableAzkar: state.morningNightAzkarNotifications,
        force: true,
      );
      return true;
    } else {
      if (!isClosed) emit(state.copyWith(prayerNotifications: false));
      await CacheService.cachePrayerToggle(false);

      await _scheduler.sync(
        location: location,
        selectedMethod: state.selectedCalculationMethod,
        enablePrayers: false,
        enableAzkar: state.morningNightAzkarNotifications,
        force: true,
      );
      return true;
    }
  }

  /// Toggles morning/evening Azkar notifications for [location] (`value` = desired state).
  /// Returns `true` if the toggle state was updated, `false` if blocked
  /// (missing [location] or denied notification permission).
  Future<bool> toggleMorningNightAzkar(
    bool value, {
    required UserLocation? location,
  }) async {
    await _initCompleter.future;

    if (value) {
      if (location == null) return false;
      final granted = await _notificationService.requestPermissions();
      if (!granted) return false;

      if (!isClosed) {
        emit(state.copyWith(morningNightAzkarNotifications: true));
      }
      await CacheService.cacheMorningNightAzkarToggle(true);

      await _scheduler.sync(
        location: location,
        selectedMethod: state.selectedCalculationMethod,
        enablePrayers: state.prayerNotifications,
        enableAzkar: true,
        force: true,
      );
      return true;
    } else {
      if (!isClosed) {
        emit(state.copyWith(morningNightAzkarNotifications: false));
      }
      await CacheService.cacheMorningNightAzkarToggle(false);

      await _scheduler.sync(
        location: location,
        selectedMethod: state.selectedCalculationMethod,
        enablePrayers: state.prayerNotifications,
        enableAzkar: false,
        force: true,
      );
      return true;
    }
  }

  /// Persists [method] (`null` = Auto by country) and forces a reschedule if any notification toggle is ON.
  Future<void> updateCalculationMethod(
    CalculationMethod? method, {
    required UserLocation? location,
  }) async {
    await _initCompleter.future;
    await CacheService.cacheCalculationMethod(method);

    if (!isClosed) {
      if (method == null) {
        emit(state.copyWith(clearCalculationMethod: true));
      } else {
        emit(state.copyWith(selectedCalculationMethod: method));
      }
    }

    if (location != null &&
        (state.prayerNotifications || state.morningNightAzkarNotifications)) {
      await scheduleNotifications(location: location, force: true);
    }
  }
}
