# Notification User Stories (`US-NOTIF`)

Covers `SettingsCubit`, `NotificationService`, `NotificationScheduler`, `ScheduleFingerprint`, `SafeNotificationBootReceiver`, `AppSettingsSection`, and `SettingsDialogs`.

---

## US-NOTIF-01: First Launch / Fresh Install — Toggles Default to OFF
- **Preconditions:** Fresh install (or uninstall + reinstall with `android:allowBackup="false"` in `AndroidManifest.xml`), regardless of Android API level (including Android <= 12 devices where notifications & exact alarms are pre-granted by the OS).
- **Flow:**
  1. `SettingsCubit._init()` runs with `isBusy: true`.
  2. `CacheService` has no `toggle_prayers` / `toggle_solar` / `user_lat` / `schedule_meta` (even if restored via D2D transfer without location, `hasLocation == false` forces toggles OFF).
- **Expected Result:**
  - Both `'تفعيل إشعارات الصلاة'` and `'أذكار الصباح والمساء'` start **OFF** (`false`).
  - `'لا تصلك الإشعارات؟'` tile is hidden.
  - Zero alarms are scheduled in `NotificationScheduler`.

## US-NOTIF-02: Enabling Toggle When Location Is Missing (`location == null`)
- **Preconditions:** User skipped location setup (`location == null`).
- **Flow:** User flips either notification switch ON in `AppSettingsSection`.
- **Expected Result:**
  - `AppSettingsSection` intercepts `value && location == null` and opens `SettingsDialogs.showLocationRequired(context)` (`'الموقع مطلوب'`), offering **`اختيار يدوياً`** and **`تحديد عبر GPS`**.
  - Calling `togglePrayerNotifications(true, location: null)` directly also returns `NotificationToggleResult.missingLocation` without prompting OS permissions.

## US-NOTIF-03: Enabling Toggle With Location — Permissions Denied or Permanently Denied
- **Preconditions:** `location != null`, user denies `POST_NOTIFICATIONS` or leaves `SCHEDULE_EXACT_ALARM` disabled in Android Settings.
- **Flow:**
  1. User flips notification switch ON -> `SettingsCubit` sets `isBusy: true` (locking switches and showing top progress indicator).
  2. `NotificationService.requestPermissions()` sets `_isRequestingPermissions = true` so `AppLifecycleState.resumed` between the two OS screens does **not** race `scheduleNotifications()`.
  3. Permission request returns `false`.
- **Expected Result:**
  - `togglePrayerNotifications` / `toggleMorningNightAzkar` returns `NotificationToggleResult.permissionDenied` and resets `isBusy: false`.
  - Switch remains **OFF** and `CacheService` stays `false`.
  - `AppSettingsSection` opens `SettingsDialogs.showNotificationPermissionRequired(context)` (`'صلاحية الإشعارات مطلوبة'`) with an **`الإعدادات`** button opening Android App Settings (`Geolocator.openAppSettings()`).

## US-NOTIF-04: Enabling Toggle With Location — Permissions Granted (7-Day Scheduling)
- **Preconditions:** `location != null`, user grants both Notifications and Alarms & Reminders.
- **Flow:**
  1. `SettingsCubit` emits the toggle ON, caches it, and runs `NotificationScheduler.sync(..., force: true)`.
  2. `NotificationScheduler` refreshes `tz.local`, cancels pending alarms via `cancelAllPendingNotifications()`, and schedules 7 consecutive calendar days of future alarms (`<= 56` total: 42 prayer IDs `1000..1041`, 14 Azkar IDs `2000..2013`).
  3. **Sunrise (`الشروق`)** always uses `PrayerNotificationSound.systemDefault`; the 5 obligatory prayers use `state.prayerNotificationSound`; Morning (`Fajr + 10m`) and Evening (`Asr + 10m`) Azkar use `systemDefault`.
  4. Saves `ScheduleFingerprint` to `CacheService`, clears `isBusy: false`.
- **Expected Result:**
  - Switch stays **ON** and `'لا تصلك الإشعارات؟'` tile appears below the Azkar switch.

## US-NOTIF-05: Error Rollback When Scheduling Throws
- **Preconditions:** `location != null`, permissions granted, `scheduleZoned` throws an unexpected platform error.
- **Expected Result:**
  - `SettingsCubit._handleNotificationToggle()` catches the exception, rolls both UI state and `CacheService` back to `previousValue`, resets `isBusy: false`, and returns `NotificationToggleResult.error`.
  - `AppSettingsSection` shows an `AppSnackBar` (`'تعذر جدولة الإشعارات، يرجى المحاولة مرة أخرى'`).

## US-NOTIF-06: Independent Toggles (Turning Prayer OFF Preserves Azkar)
- **Preconditions:** Both Prayer and Azkar toggles are ON.
- **Flow:** User flips `'تفعيل إشعارات الصلاة'` OFF.
- **Expected Result:**
  - `NotificationScheduler.sync(enablePrayers: false, enableAzkar: true, force: true)` cancels all IDs, re-schedules only the 14 Azkar alarms (`2000..2013`), and updates `ScheduleFingerprint`.
  - `'لا تصلك الإشعارات؟'` remains visible because Azkar notifications are still ON.

## US-NOTIF-07: `ScheduleFingerprint` Skip vs Automatic Refill / Invalidation
- **Preconditions:** Notifications ON, valid `ScheduleFingerprint` on disk.
- **Skip Case:** On app open/resume (`force: false`), if distance `< 20 km`, method/timezone/toggles/`hijriOffset`/sound match, and `3..7` UTC calendar days remain (`daysLeft >= 3 && daysLeft <= 7`), `NotificationScheduler.sync()` returns immediately without cancelling/re-scheduling alarms.
- **Invalidate & Reschedule Cases:** Reschedules full 7-day batch automatically whenever:
  - Fewer than 3 days remain (`daysLeft < 3`, ensuring manual-city users never run out of alarms),
  - Distance >= 20 km,
  - IANA timezone changes (e.g., travel),
  - Calculation method, Hijri offset, prayer sound, or toggle state changes.

## US-NOTIF-08: Prayer Notification Sound Selection
- **Preconditions:** Prayer notifications ON.
- **Flow:** User opens `'صوت إشعارات الصلاة'` (`PrayerSoundDialog`), previews a sound (`shortTakbeer` / `fullAdhan`), and taps **`تطبيق`**.
- **Expected Result:**
  - `SettingsCubit.updatePrayerNotificationSound()` persists the selection and triggers `scheduleNotifications(force: true)`.
  - Prayer alarms reschedule onto the sound's dedicated Android notification channel (`prayer_channel`, `prayer_channel_adhan_short`, or `prayer_channel_adhan_full`) while Sunrise stays on `prayer_channel`.

## US-NOTIF-09: External Permission Revocation (Cold Start & Warm Resume)
- **Preconditions:** One or both toggles are ON. User disables Notifications or Alarms & Reminders in Android Settings.
- **Flow A (OS kills process -> Cold Start):** `SettingsCubit._init()` sees `checkPermissions() == false` -> sets both toggles to `false` in state + `CacheService`, calls `_scheduler.cancelAll()`.
- **Flow B (OS does NOT kill process -> Warm Resume, e.g., Android 12 or exact-alarm-only revoke):** `HomePage.didChangeAppLifecycleState(resumed)` calls `SettingsCubit.scheduleNotifications()` -> sees `!hasPermissions` (and `!isRequestingPermissions && !state.isBusy`) -> calls `_disableTogglesAndCancel()`.
- **Expected Result:** Both switches automatically flip OFF and alarms/fingerprint are cleared.

## US-NOTIF-10: Device Reboot or In-Place APK Update (`SafeNotificationBootReceiver`)
- **Preconditions:** Notifications scheduled, device reboots or Play Store updates the APK (`BOOT_COMPLETED`, `MY_PACKAGE_REPLACED`, `QUICKBOOT_POWERON`).
- **Flow:**
  1. `SafeNotificationBootReceiver.onReceive()` intercepts the broadcast *before* `ScheduledNotificationBootReceiver`.
  2. `pruneExpiredNotifications()` parses `scheduled_notifications` SharedPreferences, drops any non-repeating one-shot zoned entry where `triggerMillis <= nowMillis`, and calls `.commit()` synchronously.
  3. Delegates to `ScheduledNotificationBootReceiver().onReceive()`.
- **Expected Result:** Only future alarms are re-registered with `AlarmManager`; missed prayer alerts from while the phone was powered off do **not** fire all at once on boot.

## US-NOTIF-11: OEM Battery Guidance & 5-Second Scheduled Test Notification
- **Preconditions:** At least one notification toggle is ON.
- **Flow:**
  1. User taps **`لا تصلك الإشعارات؟`** in `AppSettingsSection` -> opens `SettingsDialogs.showNotificationTroubleshooting()`.
  2. Dialog displays concise Arabic steps for **Honor/Huawei** (*App launch -> Manage manually*) and **Samsung/Android** (*Unrestricted battery / exclude from sleeping apps*), plus a **`دليل إعدادات جهازك (dontkillmyapp.com)`** link and **`إعدادات التطبيق`** button.
  3. User taps **`اختبار الإشعار (بعد ٥ ثوانٍ)`**.
- **Expected Result:**
  - `SettingsCubit.scheduleTestNotification()` checks permissions, refreshes timezone, schedules a real zoned notification on ID `9999` for `now + 5s` with the chosen prayer sound, closes the dialog, and displays an `AppSnackBar` (`'سيصل إشعار تجريبي خلال ٥ ثوانٍ (يمكنك إغلاق الشاشة للاختبار)'`).
  - If permissions were revoked, opens `showNotificationPermissionRequired` instead.
