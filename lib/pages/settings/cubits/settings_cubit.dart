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

/// Holds app settings state and coordinates persistence and notification scheduling.
class SettingsCubit extends Cubit<SettingsState> {
  /// Dedicated alarm ID for the 5-second test notification (outside prayer `1000..1045` and Azkar `2000..2014`).
  static const int testNotificationId = 9999;

  final NotificationScheduler _scheduler;
  final NotificationService _notificationService;

  /// Completed once [_init] finishes hydrating cached toggles and checking OS permissions.
  final Completer<void> _initCompleter = Completer<void>();

  /// Synchronously hydrates cached preferences and triggers async startup hydration in [_init].
  SettingsCubit(this._scheduler, this._notificationService)
    : super(
        SettingsState(
          selectedCalculationMethod: CacheService.getCalculationMethod(),
          hijriOffset: CacheService.getHijriOffset(),
          notificationBehaviour: CacheService.getNotificationBehaviour(),
          adhanReciter: CacheService.getAdhanReciter(),
          isBusy: true,
        ),
      ) {
    _init();
  }

  /// Emits [newState] only if this cubit has not been closed.
  void _safeEmit(SettingsState newState) {
    if (!isClosed) emit(newState);
  }

  /// Hydrates notification toggles from cache and resets them OFF if location or OS permissions are missing.
  Future<void> _init() async {
    try {
      bool isPrayersOn = CacheService.getPrayerToggle();
      bool isMorningNightOn = CacheService.getMorningNightAzkarToggle();

      final hasLocation = CacheService.getUserLocation() != null;
      final hasPermissions = await _notificationService.checkPermissions();
      final hadScheduledState =
          isPrayersOn || isMorningNightOn || CacheService.getScheduleFingerprint() != null;

      if (!hasPermissions || !hasLocation) {
        if (isPrayersOn) {
          isPrayersOn = false;
          await CacheService.cachePrayerToggle(false);
        }
        if (isMorningNightOn) {
          isMorningNightOn = false;
          await CacheService.cacheMorningNightAzkarToggle(false);
        }
        if (hadScheduledState) {
          await _scheduler.cancelAll();
        }
      }

      _safeEmit(
        state.copyWith(
          prayerNotifications: isPrayersOn,
          morningNightAzkarNotifications: isMorningNightOn,
          isBusy: false,
        ),
      );
    } finally {
      if (state.isBusy) {
        _safeEmit(state.copyWith(isBusy: false));
      }
      if (!_initCompleter.isCompleted) {
        _initCompleter.complete();
      }
    }
  }

  /// Turns both notification toggles OFF in state/cache and cancels scheduled alarms.
  Future<void> _disableTogglesAndCancel() async {
    if (state.prayerNotifications) {
      await CacheService.cachePrayerToggle(false);
    }
    if (state.morningNightAzkarNotifications) {
      await CacheService.cacheMorningNightAzkarToggle(false);
    }
    if (state.prayerNotifications || state.morningNightAzkarNotifications) {
      _safeEmit(state.copyWith(prayerNotifications: false, morningNightAzkarNotifications: false));
    }
    await _scheduler.cancelAll();
  }

  /// Reconciles OS permissions and syncs the 7-day notification schedule for [location].
  ///
  /// Raises `isBusy` only when [_scheduler.sync] actually reschedules (via `onWillReschedule`).
  Future<void> scheduleNotifications({
    required UserLocation? location,
    bool force = false,
  }) async {
    await _initCompleter.future;

    if (_notificationService.isRequestingPermissions || state.isBusy) return;

    if (!state.prayerNotifications &&
        !state.morningNightAzkarNotifications &&
        CacheService.getScheduleFingerprint() == null) {
      return;
    }

    final hasPermissions = await _notificationService.checkPermissions();
    if (!hasPermissions) {
      if (state.prayerNotifications || state.morningNightAzkarNotifications) {
        await _disableTogglesAndCancel();
      }
      return;
    }

    if (location == null) return;

    bool raisedBusy = false;
    try {
      await _scheduler.sync(
        location: location,
        selectedMethod: state.selectedCalculationMethod,
        enablePrayers: state.prayerNotifications,
        enableAzkar: state.morningNightAzkarNotifications,
        hijriOffset: state.hijriOffset,
        notificationBehaviour: state.notificationBehaviour,
        adhanReciter: state.adhanReciter,
        force: force,
        onWillReschedule: () {
          raisedBusy = true;
          _safeEmit(state.copyWith(isBusy: true));
        },
      );
    } finally {
      if (raisedBusy) {
        _safeEmit(state.copyWith(isBusy: false));
      }
    }
  }

  /// Applies notification toggles, behaviour, and reciter in a single batch with rollback on sync failure.
  Future<NotificationToggleResult> applyNotificationSettings({
    required bool prayerNotifications,
    required bool morningNightAzkarNotifications,
    required NotificationBehaviour notificationBehaviour,
    required AdhanReciter adhanReciter,
    required UserLocation? location,
  }) async {
    await _initCompleter.future;
    if (isClosed || state.isBusy) return NotificationToggleResult.busy;

    final previousPrayers = state.prayerNotifications;
    final previousAzkar = state.morningNightAzkarNotifications;
    final previousBehaviour = state.notificationBehaviour;
    final previousReciter = state.adhanReciter;

    // Short-circuit 1: Exit immediately if all 4 values already match saved state
    // (avoids redundant disk writes, permission prompts, and alarm rescheduling).
    final hasChanges =
        prayerNotifications != previousPrayers ||
        morningNightAzkarNotifications != previousAzkar ||
        notificationBehaviour != previousBehaviour ||
        adhanReciter != previousReciter;
    if (!hasChanges) return NotificationToggleResult.updated;

    // Short-circuit 2: Decide whether OS alarms actually need to be rebuilt or cancelled.
    // - Flipping either toggle ON/OFF always affects scheduled alarms.
    // - Changing notificationBehaviour only affects alarms when prayer notifications are ON.
    // - Changing adhanReciter only affects alarms when prayers are ON AND behaviour uses custom audio
    //   (changing reciter while on systemDefault or while prayers are OFF changes no alarm).
    // When `needsSync` is false, we still persist the new preferences below without touching
    // OS permissions or rebuilding the 7-day alarm batch.
    final enablingAny = prayerNotifications || morningNightAzkarNotifications;
    final prayerAlarmsAffected =
        prayerNotifications != previousPrayers ||
        (prayerNotifications &&
            (notificationBehaviour != previousBehaviour ||
                (notificationBehaviour.usesCustomAudio && adhanReciter != previousReciter)));
    final azkarAlarmsAffected = morningNightAzkarNotifications != previousAzkar;
    final needsSync = prayerAlarmsAffected || azkarAlarmsAffected;

    _safeEmit(state.copyWith(isBusy: true));

    try {
      if (enablingAny && needsSync) {
        if (location == null) return NotificationToggleResult.missingLocation;
        final granted = await _notificationService.requestPermissions();
        if (!granted) return NotificationToggleResult.permissionDenied;
      }

      _safeEmit(
        state.copyWith(
          prayerNotifications: prayerNotifications,
          morningNightAzkarNotifications: morningNightAzkarNotifications,
          notificationBehaviour: notificationBehaviour,
          adhanReciter: adhanReciter,
        ),
      );

      try {
        await CacheService.cachePrayerToggle(prayerNotifications);
        await CacheService.cacheMorningNightAzkarToggle(morningNightAzkarNotifications);
        await CacheService.cacheNotificationBehaviour(notificationBehaviour);
        await CacheService.cacheAdhanReciter(adhanReciter);

        if (needsSync) {
          await _scheduler.sync(
            location: location,
            selectedMethod: state.selectedCalculationMethod,
            enablePrayers: prayerNotifications,
            enableAzkar: morningNightAzkarNotifications,
            hijriOffset: state.hijriOffset,
            notificationBehaviour: notificationBehaviour,
            adhanReciter: adhanReciter,
            force: true,
          );
        }
        return NotificationToggleResult.updated;
      } catch (_) {
        // Roll back state and cache if scheduling throws mid-flight.
        _safeEmit(
          state.copyWith(
            prayerNotifications: previousPrayers,
            morningNightAzkarNotifications: previousAzkar,
            notificationBehaviour: previousBehaviour,
            adhanReciter: previousReciter,
          ),
        );
        await CacheService.cachePrayerToggle(previousPrayers);
        await CacheService.cacheMorningNightAzkarToggle(previousAzkar);
        await CacheService.cacheNotificationBehaviour(previousBehaviour);
        await CacheService.cacheAdhanReciter(previousReciter);
        return NotificationToggleResult.error;
      }
    } finally {
      _safeEmit(state.copyWith(isBusy: false));
    }
  }

  /// Schedules a 5-second test notification using the saved behaviour and reciter.
  Future<TestNotificationResult> scheduleTestNotification() async {
    await _initCompleter.future;
    try {
      final hasPermissions = await _notificationService.checkPermissions();
      if (!hasPermissions) return TestNotificationResult.permissionDenied;

      await _notificationService.refreshLocalTimezone();
      await _notificationService.scheduleZoned(
        id: testNotificationId,
        title: 'اختبار إشعارات الصلاة',
        body: 'إشعارات زاد المسلم تعمل بنجاح',
        time: DateTime.now().add(const Duration(seconds: 5)),
        notificationBehaviour: state.notificationBehaviour,
        reciter: state.adhanReciter,
      );
      return TestNotificationResult.scheduled;
    } catch (_) {
      return TestNotificationResult.error;
    }
  }

  /// Persists [method] (`null` = Auto), updates state, and reschedules alarms if enabled.
  Future<void> updateCalculationMethod(
    CalculationMethod? method, {
    required UserLocation? location,
  }) async {
    await _initCompleter.future;
    if (isClosed || state.isBusy) return;
    await CacheService.cacheCalculationMethod(method);

    _safeEmit(
      method == null
          ? state.copyWith(clearCalculationMethod: true)
          : state.copyWith(selectedCalculationMethod: method),
    );

    if (location != null && (state.prayerNotifications || state.morningNightAzkarNotifications)) {
      await scheduleNotifications(location: location, force: true);
    }
  }

  /// Clamps and persists [offset] (`-2..+2`), updates state, and reschedules alarms if enabled.
  Future<void> updateHijriOffset(int offset, {required UserLocation? location}) async {
    await _initCompleter.future;
    if (isClosed || state.isBusy) return;
    final clamped = offset.clamp(-2, 2);
    await CacheService.cacheHijriOffset(clamped);

    _safeEmit(state.copyWith(hijriOffset: clamped));

    if (location != null && (state.prayerNotifications || state.morningNightAzkarNotifications)) {
      await scheduleNotifications(location: location, force: true);
    }
  }
}
