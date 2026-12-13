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
  /// Dedicated alarm ID for the 5-second troubleshooting test notification
  /// (outside prayer `1000..1045` and Azkar `2000..2014` ranges).
  static const int testNotificationId = 9999;

  /// For coordinating alarm ranges and fingerprint checks.
  final NotificationScheduler _scheduler;

  /// For checking and requesting OS permissions.
  final NotificationService _notificationService;

  /// Signals when `_init()` has finished loading cached settings and checking OS permissions,
  /// so early `scheduleNotifications()` calls never read uninitialized default `false` state.
  final Completer<void> _initCompleter = Completer<void>();

  /// Creates the cubit (via `BlocProvider(lazy: false)` in `main()`), immediately hydrates
  /// synchronous preferences from [CacheService] so Frame 1 never flickers, and starts [_init]
  /// to verify notification permissions and location invariants.
  SettingsCubit(this._scheduler, this._notificationService)
    : super(
        SettingsState(
          selectedCalculationMethod: CacheService.getCalculationMethod(),
          hijriOffset: CacheService.getHijriOffset(),
          prayerNotificationSound: CacheService.getPrayerNotificationSound(),
          isBusy: true,
        ),
      ) {
    _init();
  }

  /// Emits [newState] only if this cubit has not already been closed.
  void _safeEmit(SettingsState newState) {
    if (!isClosed) emit(newState);
  }

  /// Hydrates notification toggles from [CacheService], resetting them to `false` if OS
  /// permissions are revoked or no location is cached.
  ///
  /// Called once from the [SettingsCubit] constructor at app startup.
  Future<void> _init() async {
    try {
      bool isPrayersOn = CacheService.getPrayerToggle();
      bool isMorningNightOn = CacheService.getMorningNightAzkarToggle();

      // Enforce both invariants on startup: toggles can stay ON only if a location is saved AND
      // OS permissions are granted. Prevents restored/uncached toggles from starting ON on first
      // launch (especially on Android <= 12 where notification & exact-alarm permissions are pre-granted).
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
      // Ensure switches never stay stuck disabled even if an unexpected init error occurs.
      if (state.isBusy) {
        _safeEmit(state.copyWith(isBusy: false));
      }
      // Unblock any pending scheduleNotifications/toggle calls waiting on startup hydration.
      if (!_initCompleter.isCompleted) {
        _initCompleter.complete();
      }
    }
  }

  /// Resets any ON notification toggles in both state and cache and cancels scheduled alarms.
  ///
  /// Called by [scheduleNotifications] when OS permissions were revoked externally.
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

  /// Synchronizes schedules once a real [location] has settled, and reconciles
  /// externally revoked OS permissions when returning to the app.
  ///
  /// Called by:
  /// - `HomePage._syncNotificationsIfSettled` on `initState` post-frame callback and `AppLifecycleState.resumed`.
  /// - `HomePage`'s `BlocListener<PrayerTimesCubit>` when location first settles or changes (`force: isManualRefresh`).
  /// - [updateCalculationMethod], [updateHijriOffset], and [updatePrayerNotificationSound] (`force: true`).
  Future<void> scheduleNotifications({
    required UserLocation? location, // Active resolved/manual location; skipped if null.
    bool force = false, // When true, forces full reschedule bypassing ScheduleFingerprint.
  }) async {
    // Wait until startup hydration completes before reading state toggles, method, or offset.
    await _initCompleter.future;

    // Skip resume/listener reconciliation while an OS permission prompt or toggle sync is in flight,
    // so AppLifecycleState.resumed between Push Notification and Alarms & Reminders dialogs never races it.
    if (_notificationService.isRequestingPermissions || state.isBusy) return;

    // If both toggles are already OFF and no stale fingerprint remains, nothing needs checking or cancelling.
    if (!state.prayerNotifications &&
        !state.morningNightAzkarNotifications &&
        CacheService.getScheduleFingerprint() == null) {
      return;
    }

    // Reconcile externally revoked OS permissions (e.g., revoking Alarms & Reminders or Notifications
    // on Android <= 12 without the OS killing the app process) so switches never stay stuck ON.
    final hasPermissions = await _notificationService.checkPermissions();
    if (!hasPermissions) {
      if (state.prayerNotifications || state.morningNightAzkarNotifications) {
        await _disableTogglesAndCancel();
      }
      return;
    }

    if (location == null) return;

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

  /// Shared toggle handler enforcing busy locking, location/permission checks, and rollback on sync error.
  ///
  /// Called internally by [togglePrayerNotifications] and [toggleMorningNightAzkar].
  Future<NotificationToggleResult> _handleNotificationToggle({
    required bool value,
    required UserLocation? location,
    required bool isPrayer,
  }) async {
    await _initCompleter.future;
    if (isClosed || state.isBusy) return NotificationToggleResult.busy;

    _safeEmit(state.copyWith(isBusy: true));

    try {
      if (value) {
        if (location == null) return NotificationToggleResult.missingLocation;
        final granted = await _notificationService.requestPermissions();
        if (!granted) return NotificationToggleResult.permissionDenied;
      }

      final previousValue = isPrayer
          ? state.prayerNotifications
          : state.morningNightAzkarNotifications;

      // Update UI state, persist toggle, and force-sync alarms; roll back if scheduling fails.
      _safeEmit(
        isPrayer
            ? state.copyWith(prayerNotifications: value)
            : state.copyWith(morningNightAzkarNotifications: value),
      );

      try {
        if (isPrayer) {
          await CacheService.cachePrayerToggle(value);
        } else {
          await CacheService.cacheMorningNightAzkarToggle(value);
        }
        await _scheduler.sync(
          location: location,
          selectedMethod: state.selectedCalculationMethod,
          enablePrayers: isPrayer ? value : state.prayerNotifications,
          enableAzkar: isPrayer ? state.morningNightAzkarNotifications : value,
          hijriOffset: state.hijriOffset,
          prayerSound: state.prayerNotificationSound,
          force: true,
        );
        return NotificationToggleResult.updated;
      } catch (_) {
        _safeEmit(
          isPrayer
              ? state.copyWith(prayerNotifications: previousValue)
              : state.copyWith(morningNightAzkarNotifications: previousValue),
        );
        if (isPrayer) {
          await CacheService.cachePrayerToggle(previousValue);
        } else {
          await CacheService.cacheMorningNightAzkarToggle(previousValue);
        }
        return NotificationToggleResult.error;
      }
    } finally {
      _safeEmit(state.copyWith(isBusy: false));
    }
  }

  /// Toggles daily prayer notifications for [location] (`value` = desired state).
  ///
  /// Called when the user flips the prayer notifications switch in `AppSettingsSection`.
  Future<NotificationToggleResult> togglePrayerNotifications(
    bool value, {
    required UserLocation? location,
  }) => _handleNotificationToggle(value: value, location: location, isPrayer: true);

  /// Toggles morning/evening Azkar notifications for [location] (`value` = desired state).
  ///
  /// Called when the user flips the Azkar notifications switch in `AppSettingsSection`.
  Future<NotificationToggleResult> toggleMorningNightAzkar(
    bool value, {
    required UserLocation? location,
  }) => _handleNotificationToggle(value: value, location: location, isPrayer: false);

  /// Schedules a one-off 5-second test notification using [testNotificationId] and the active
  /// prayer sound so users on restrictive OEMs (e.g., Honor/Samsung) can verify background delivery.
  ///
  /// Called when tapping "اختبار الإشعار (بعد ٥ ثوانٍ)" in `SettingsDialogs.showNotificationTroubleshooting`.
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
        sound: state.prayerNotificationSound,
      );
      return TestNotificationResult.scheduled;
    } catch (_) {
      return TestNotificationResult.error;
    }
  }

  /// Persists [method] (`null` = Auto by country), notifies listeners, and reschedules if enabled.
  ///
  /// Called when the user picks a calculation method in `CalculationMethodDialog`.
  Future<void> updateCalculationMethod(
    CalculationMethod? method, {
    required UserLocation? location,
  }) async {
    // 1. Wait for startup init and save the chosen method to disk first so listeners read the fresh value.
    await _initCompleter.future;
    await CacheService.cacheCalculationMethod(method);

    // 2. Emit updated SettingsState (triggers HomePage listener to refresh PrayerTimesCubit immediately).
    _safeEmit(
      method == null
          ? state.copyWith(clearCalculationMethod: true)
          : state.copyWith(selectedCalculationMethod: method),
    );

    // 3. Force notification rescheduling when a location exists and at least one toggle is ON.
    if (location != null && (state.prayerNotifications || state.morningNightAzkarNotifications)) {
      await scheduleNotifications(location: location, force: true);
    }
  }

  /// Persists [offset] (`-2..+2`), notifies listeners, and reschedules if any notification toggle is ON.
  ///
  /// Called when the user adjusts the Hijri offset in `HijriOffsetDialog`.
  Future<void> updateHijriOffset(int offset, {required UserLocation? location}) async {
    // 1. Wait for startup init, clamp to supported range (-2..+2), and persist to disk.
    await _initCompleter.future;
    final clamped = offset.clamp(-2, 2);
    await CacheService.cacheHijriOffset(clamped);

    // 2. Emit updated SettingsState so SummaryCard Hijri date and Ramadan Isha recalculate immediately.
    _safeEmit(state.copyWith(hijriOffset: clamped));

    // 3. Force notification rescheduling when a location exists and at least one toggle is ON.
    if (location != null && (state.prayerNotifications || state.morningNightAzkarNotifications)) {
      await scheduleNotifications(location: location, force: true);
    }
  }

  /// Persists the chosen prayer notification [sound] and reschedules prayer alarms if enabled.
  ///
  /// Called when the user taps "تطبيق" in `PrayerSoundDialog`.
  Future<void> updatePrayerNotificationSound(
    PrayerNotificationSound sound, {
    required UserLocation? location,
  }) async {
    await _initCompleter.future;
    await CacheService.cachePrayerNotificationSound(sound);

    _safeEmit(state.copyWith(prayerNotificationSound: sound));

    if (location != null && state.prayerNotifications) {
      await scheduleNotifications(location: location, force: true);
    }
  }
}
