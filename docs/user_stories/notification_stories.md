# Notification User Stories (`US-NOTIF`)

Covers `SettingsCubit`, `NotificationService`, `NotificationScheduler`, `ScheduleFingerprint`, `SafeNotificationBootReceiver`, `NotificationSettingsPage`, `NotificationBehaviourSelector`, `AdhanReciterDialog`, `AppSettingsSection`, and `SettingsDialogs`.

---

## US-NOTIF-01: First Launch / Fresh Install — Defaults
- **Preconditions:** Fresh install (or uninstall + reinstall with `android:allowBackup="false"` in `AndroidManifest.xml`), regardless of Android API level.
- **Expected Result:**
  - Both `'تفعيل إشعارات الصلاة'` and `'أذكار الصباح والمساء'` start **OFF** (`false`).
  - Default notification behaviour is **`صوت النظام`** (`NotificationBehaviour.systemDefault`).
  - Default Adhan reciter is **`ناصر القطامي`** (`AdhanReciter.naserAlQattamy`).
  - `'لا تصلك الإشعارات؟'` tile is hidden and zero alarms are scheduled.

## US-NOTIF-02: Navigating to Dedicated Notification Settings
- **Flow:** User opens Settings (`SettingsPage`) and taps **`الإشعارات`** in `AppSettingsSection`.
- **Expected Result:**
  - Pushes `NotificationSettingsPage` with Prayer/Azkar switches, `NotificationBehaviourSelector` (`صوت النظام` | `تكبير قصير` | `أذان كامل`), Sheikh selector tile (`صوت المؤذن`), troubleshooting tile (when saved notifications are ON), and bottom **`تطبيق`** button.
  - Main Settings keeps Location, Calculation Method, and Hijri Offset directly accessible and locks them with a top progress bar whenever notification rescheduling runs.

## US-NOTIF-03: Enabling Toggle When Location Is Missing (`location == null`)
- **Flow:** User flips either notification switch ON in `NotificationSettingsPage` when `location == null`.
- **Expected Result:**
  - Intercepted immediately to show `SettingsDialogs.showLocationRequired(context)` (`'الموقع مطلوب'`) without turning the switch ON.
  - Calling `applyNotificationSettings(...)` directly with `location: null` when enabling also returns `NotificationToggleResult.missingLocation`.

## US-NOTIF-04: Draft Edits, Reciter Preview & Atomic Apply
- **Preconditions:** `location != null`.
- **Flow:**
  1. User toggles switches and selects **`تكبير قصير`** or **`أذان كامل`** in `NotificationBehaviourSelector` (no audio plays on segmented buttons; selecting **`صوت النظام`** disables **`صوت المؤذن`**).
  2. User taps **`صوت المؤذن`**, previews **`ناصر القطامي`**, **`أذان مكة المكرمة`**, or **`سيد النقشبندي`** in `AdhanReciterDialog` (playing the matching short or full `res/raw/` clip), and taps **`اختيار`**.
  3. Zero alarms are scheduled while editing.
  4. User taps **`تطبيق`**.
- **Expected Result:**
  - `SettingsCubit.applyNotificationSettings(...)` sets `isBusy: true` (showing the top `LinearProgressIndicator` and locking controls/back), requests OS permissions if needed, persists all 4 values, schedules the 7-day batch **once**, clears `isBusy`, shows a confirmation snackbar, and stays on `NotificationSettingsPage` with **`تطبيق`** disabled until new edits are made.
  - **Sunrise (`الشروق`)** stays `systemDefault`; the 5 obligatory prayers use `(notificationBehaviour, adhanReciter)`; Azkar alarms use `systemDefault`.

## US-NOTIF-05: Unsaved Changes Confirmation Dialog
- **Flow:** User modifies any setting on `NotificationSettingsPage` and taps Back (AppBar arrow or Android Back) without tapping **`تطبيق`**.
- **Expected Result:**
  - `PopScope` intercepts navigation and displays **`تغييرات غير محفوظة`** with **`تجاهل`** (discards draft and pops immediately) and **`تطبيق`** (applies changes with progress bar and pops back once succeeded).
  - If there are no unsaved changes (including after tapping the page's **`تطبيق`** button), Back pops immediately with no dialog.

## US-NOTIF-06: Permission Denied & Error Rollback
- **Permission Denied:** `applyNotificationSettings(...)` returns `NotificationToggleResult.permissionDenied`, keeps saved state untouched, clears `isBusy`, stays on `NotificationSettingsPage`, and opens `SettingsDialogs.showNotificationPermissionRequired(context)`.
- **Scheduling Error:** Catch rolls back all 4 fields in both `SettingsState` and `CacheService`, clears `isBusy`, stays on `NotificationSettingsPage`, and shows an `AppSnackBar`.

## US-NOTIF-07: `ScheduleFingerprint` Skip, Refill & Legacy Upgrade Migration
- **Skip Case:** On app open/resume (`force: false`), valid fingerprint (`< 20 km`, same method/timezone/toggles/`hijriOffset`/behaviour/reciter, `3..7` days left) skips scheduling with zero `isBusy` flicker.
- **Upgrade Self-Healing (<= v2.3.0 -> v2.4+):**
  - `NotificationService.init()` removes legacy channels (`prayer_channel_adhan_short`, `prayer_channel_adhan_full`).
  - `CacheService.getNotificationBehaviour()` reads the preserved legacy `'prayer_notification_sound'` key so existing users keep `fullAdhan` / `shortTakbeer`, and `getAdhanReciter()` defaults to `AdhanReciter.naserAlQattamy`.
  - `ScheduleFingerprint.tryFromJson()` returns `null` for legacy payloads lacking `notificationBehaviourName` / `adhanReciterName`, causing `NotificationScheduler.sync()` on startup to cancel old alarms, clear the legacy fingerprint, and schedule + cache a fresh 7-day batch on the new channels.

## US-NOTIF-08: External Permission Revocation, Reboot & OEM Troubleshooting
- External permission revocation (cold start via `_init` or warm resume via `scheduleNotifications`) resets toggles OFF and cancels alarms.
- `SafeNotificationBootReceiver` prunes expired one-shot alarms on reboot/APK update before re-registering future alarms.
- **`لا تصلك الإشعارات؟`** inside `NotificationSettingsPage` includes OEM battery tips, a notification-volume reminder, and the 5-second test notification using the saved behaviour & reciter.
