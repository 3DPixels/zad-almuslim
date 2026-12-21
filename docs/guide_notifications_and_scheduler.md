# Local Notifications & `NotificationScheduler`

**Key Files:**
- `lib/utils/app_sounds.dart`
- `lib/utils/enums.dart` (`NotificationBehaviour`, `AdhanReciter`)
- `lib/services/audio_service.dart`
- `lib/services/notification_service.dart`
- `lib/services/notification_scheduler.dart`
- `lib/data/models/schedule_fingerprint.dart`
- `lib/pages/settings/cubits/settings_cubit.dart`
- `lib/pages/settings/notification_settings_page.dart`
- `lib/pages/settings/widgets/notification_behaviour_selector.dart`
- `lib/pages/settings/widgets/adhan_reciter_dialog.dart`
- `lib/pages/home/view.dart`
- `docs/guide_safe_notification_boot_receiver.md` *(for reboot/app-update handling)*

---

## 1. Single-Copy Audio Storage (`android/app/src/main/res/raw/`)

- All 6 Adhan `.mp3` files (`adhan_naser_alqattamy[_short]`, `adhan_makah[_short]`, `adhan_nakshabandi[_short]`) live **exclusively** in `android/app/src/main/res/raw/` (protected by `keep.xml`'s `@raw/*`).
- `flutter_local_notifications` plays them via `RawResourceAndroidNotificationSound(<resourceName>)`.
- `AudioService.playRawResource(<resourceName>)` previews the exact same files via Media3's `android.resource:///raw/<resourceName>` URI — avoiding ~7.4 MB of duplicated Flutter assets while keeping `AudioService.playAsset(...)` available for future Azkar audio assets.

---

## 2. `NotificationService` (`lib/services/notification_service.dart`)

- **What it does:** Wraps `FlutterLocalNotificationsPlugin`, timezone database initialization (`tz.local`), OS notification + exact-alarm permission checks/prompts, legacy channel cleanup, and zoned alarm registration.
- **Channel mapping:** Each `(NotificationBehaviour, AdhanReciter)` combination maps to an immutable Android notification channel:
  - `systemDefault` → `prayer_channel` (default OS notification sound)
  - `shortTakbeer` → `prayer_channel_short_<reciter.channelKey>` (`<reciter.shortRawResource>`)
  - `fullAdhan` → `prayer_channel_full_<reciter.channelKey>` (`<reciter.fullRawResource>`)
- **Legacy upgrade cleanup:** `init()` deletes deprecated pre-v2.4 channels (`prayer_channel_adhan_short`, `prayer_channel_adhan_full`) on Android 8+.

---

## 3. `ScheduleFingerprint` (`lib/data/models/schedule_fingerprint.dart`)

- Immutable snapshot of the last scheduled notification batch (`lastScheduledDate`, `latitude`, `longitude`, `effectiveMethodName`, `timezone`, `prayersEnabled`, `azkarEnabled`, `hijriOffset`, `notificationBehaviourName`, `adhanReciterName`).
- `isStillValid(...)` returns `true` only when `distanceMeters < 20000`, all active schedule settings match (`adhanReciterName` is checked only when `prayersEnabled && notificationBehaviourName != 'systemDefault'`), and `3..7` UTC-normalized calendar days remain.
- **Legacy migration:** `tryFromJson()` requires both `notificationBehaviourName` and `adhanReciterName` so pre-v2.4 fingerprints return `null`, triggering an automatic one-time reschedule onto the new valid per-reciter channels on first launch after update.

---

## 4. `NotificationScheduler` (`lib/services/notification_scheduler.dart`)

- Serializes all notification scheduling/cancellation operations through a FIFO queue (`_operationQueue`) and maintains a rolling 7-day window (`<= 56` alarms total: prayer IDs `1000..1045`, Azkar IDs `2000..2014`).
- Invokes optional `onWillReschedule` only after the fingerprint check confirms real OS rescheduling is about to run, so valid-fingerprint app resumes never flash a progress bar.
- Obligatory prayers use `(notificationBehaviour, adhanReciter)`; Sunrise (`الشروق`) and Morning/Evening Azkar always use `systemDefault`.

---

## 5. `SettingsCubit` & `NotificationSettingsPage`

- **Draft-and-Apply UI:** `NotificationSettingsPage` edits prayer/Azkar toggles, `NotificationBehaviourSelector` (`صوت النظام` | `تكبير قصير` | `أذان كامل`), and Adhan reciter (`AdhanReciterDialog` with live audio preview) in local UI state, committing everything in a single `SettingsCubit.applyNotificationSettings(...)` call when the user taps **تطبيق**. Tapping the page's **تطبيق** button saves and stays on the page; leaving with unsaved changes opens a confirmation dialog (**تجاهل** or **تطبيق**, both popping back once done).
- **Main Settings busy feedback:** `updateCalculationMethod`, `updateHijriOffset`, and location-change `scheduleNotifications` raise `state.isBusy` via `onWillReschedule` only while an actual reschedule is running, locking `AppSettingsSection` tiles and displaying the top progress bar.
