# Caching, Lifecycle & Cross-Feature User Stories (`US-CACHE` / `US-INT`)

Covers `CacheService`, `AzkarCacheService`, `SharedPrefsStore`, `AndroidManifest.xml`, `HomePage`, `SettingsCubit`, `PrayerTimesCubit`, and `NotificationScheduler`.

---

## US-CACHE-01: Uninstall & Reinstall Clean Slate (`allowBackup="false"`)
- **Preconditions:** User enabled notifications and set a location during testing (e.g., closed testing -> production Play Store install) on Android <= 12 (Samsung A-series) or Android 13+.
- **Flow:** User uninstalls the app and reinstalls it from Google Play.
- **Expected Result:**
  - `android:allowBackup="false"` in `AndroidManifest.xml` prevents Android Auto Backup from restoring `FlutterSharedPreferences.preferences_pb` (`toggle_prayers`, `toggle_solar`, `schedule_meta`, `user_lat/lng`, `location_prompt_seen`).
  - Fresh launch always shows the welcome location dialog and starts with both notification toggles **OFF**—never showing restored ON toggles with 0 OS alarms.

## US-CACHE-02: Startup Invariant Guard (Location Missing After D2D Transfer or Partial Restore)
- **Preconditions:** Hypothetical device-to-device transfer or corrupted/partial store where `toggle_prayers == true` on disk while `CacheService.getUserLocation() == null` and OS permissions are granted.
- **Flow:** `SettingsCubit._init()` runs on cold start.
- **Expected Result:**
  - `hasLocation == false` triggers `_init()`'s cleanup branch, resetting `toggle_prayers` and `toggle_solar` to `false`, cancelling alarms, and clearing `ScheduleFingerprint`.

## US-CACHE-03: `SharedPrefsStore` Synchronous Write-Through Cache & Serialized Writes
- **Preconditions:** Rapid consecutive writes (e.g., `cacheUserLocation` writing 5–6 keys, or toggling switches and changing calculation method immediately).
- **Flow:** `SharedPrefsStore` delegates directly to `SharedPreferencesWithCache`, which updates its in-memory cache synchronously before dispatching serialized Android DataStore edits.
- **Expected Result:**
  - Immediate subsequent reads (`CacheService.getUserLocation()`, `getPrayerToggle()`, etc.) always observe the latest write without waiting for async disk flush, and out-of-order disk races cannot occur.

## US-CACHE-04: Azkar Daily Progress Persistence & Midnight Rollover
- **Preconditions:** User opens Morning (`DuaTime.day`) or Evening (`DuaTime.night`) Azkar, completes several items, and closes the app.
- **Flow:**
  - **Same Day:** `AzkarCacheService.getDailyProgress()` reads matching `todayKey()` (`YYYY-M-D`) and restores completion flags; non-daily categories (`afterPrayer`, `beforeSleep`, `afterSleep`) always start fresh while still incrementing lifetime `azkarCount`.
  - **After Midnight / Next Day:** `decoded['date'] != todayKey()` automatically clears the stale daily key and returns empty progress (`0/total`).

## US-INT-01: Startup Synchronization Race Guard (`_initCompleter`)
- **Preconditions:** Cached location + cached toggles ON on cold start.
- **Flow:** `HomePage._syncNotificationsIfSettled()` or `BlocListener<PrayerTimesCubit>` calls `SettingsCubit.scheduleNotifications(location)` before `SettingsCubit._init()` finishes its async `checkPermissions()` call.
- **Expected Result:**
  - `scheduleNotifications()` awaits `_initCompleter.future` before reading `state.prayerNotifications`, `selectedCalculationMethod`, `hijriOffset`, `notificationBehaviour`, or `adhanReciter`, preventing startup default `false` values from cancelling alarms.

## US-INT-02: Lifecycle Resume During Interactive Permission Flow
- **Preconditions:** User taps a notification toggle ON on Android 14+.
- **Flow:**
  1. `SettingsCubit` sets `isBusy: true`.
  2. `NotificationService.requestPermissions()` sets `_isRequestingPermissions = true`, shows Push Notification dialog, then opens Alarms & Reminders Settings.
  3. Between those screens, `HomePage.didChangeAppLifecycleState(resumed)` fires `SettingsCubit.scheduleNotifications()`.
- **Expected Result:**
  - `scheduleNotifications()` sees `_notificationService.isRequestingPermissions || state.isBusy` and returns early, never resetting toggles mid-flow.

## US-INT-03: Sequential FIFO Scheduling Under Overlapping Events
- **Preconditions:** User taps a toggle, changes calculation method, and triggers pull-to-refresh in quick succession.
- **Expected Result:**
  - `NotificationScheduler._enqueue` serializes every `sync()` / `cancelAll()` call on `_operationQueue` in strict FIFO order so cancelling/writing alarm IDs `1000..1045` & `2000..2014` and saving `ScheduleFingerprint` never interleave.
  - Meanwhile, `SettingsState.isBusy` keeps the notification switches locked until the toggle's queued `sync()` completes.
