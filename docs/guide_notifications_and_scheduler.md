# Local Notifications & `NotificationScheduler`

**Key Files:**
- `lib/services/notification_service.dart`
- `lib/services/notification_scheduler.dart`
- `lib/data/models/schedule_fingerprint.dart`
- `lib/pages/settings/cubits/settings_cubit.dart`
- `lib/pages/home/view.dart`
- `docs/guide_safe_notification_boot_receiver.md` *(for reboot/app-update handling)*

---

## 1. `NotificationService` (`lib/services/notification_service.dart`)

- **What it does:** Wraps `FlutterLocalNotificationsPlugin`, timezone database initialization (`tz.local`), OS notification + exact-alarm permission checks/prompts, range cancellations, and zoned alarm registration.
- **What it takes:**
  - `init()`, `refreshLocalTimezone()`, `checkPermissions()`, `requestPermissions()` → no arguments.
  - `cancelRange(int startId, int endId)` → inclusive alarm ID range.
  - `scheduleZoned({String? title, String? body, required int id, required DateTime time})` → notification text, unique alarm ID, and future local `DateTime`.
- **What it produces:**
  - `refreshLocalTimezone()` updates `tz.local` from OS (`FlutterTimezone`) with `'UTC'` fallback on unknown OEM aliases and returns the IANA string.
  - `checkPermissions()` returns `true` only if both `POST_NOTIFICATIONS` and `SCHEDULE_EXACT_ALARM` are granted (no dialog shown).
  - `requestPermissions()` prompts the user (guarded by `_isRequestingPermissions`) and returns `true` if both are granted.
  - `scheduleZoned()` skips timestamps in the past, schedules with `exactAllowWhileIdle`, and falls back to `inexactAllowWhileIdle` if `exact_alarms_not_permitted` is thrown.

---

## 2. `ScheduleFingerprint` (`lib/data/models/schedule_fingerprint.dart`)

- **What it does:** Immutable snapshot of the last scheduled notification batch (`lastScheduledDate`, `latitude`, `longitude`, `effectiveMethodName`, `timezone`, `prayersEnabled`, `azkarEnabled`, `hijriOffset`) used to avoid cancelling/re-scheduling OS alarms unnecessarily.
- **What it takes:** `isStillValid({now, effectiveMethodName, timezone, prayersEnabled, azkarEnabled, distanceMeters, hijriOffset})`.
- **What it produces:** `bool` — returns `true` only if `distanceMeters < 20000`, all settings/method/timezone/toggles/`hijriOffset` match, and `3..7` UTC-normalized calendar days remain until `lastScheduledDate`.

---

## 3. `NotificationScheduler` (`lib/services/notification_scheduler.dart`)

- **What it does:** Serializes all notification scheduling/cancellation operations through a FIFO queue (`_operationQueue`) and maintains a rolling 7-day window (`<= 56` alarms total: prayer IDs `1000..1045`, Azkar IDs `2000..2014`).
- **What it takes:**
  - `cancelAll()` → no arguments.
  - `sync({required UserLocation? location, required CalculationMethod? selectedMethod, required bool enablePrayers, required bool enableAzkar, int hijriOffset = 0, bool force = false})`.
- **What it produces:**
  - Enqueues work sequentially via `_enqueue`.
  - When `location == null` or both toggles are `false`: cancels both ID ranges and clears `ScheduleFingerprint`.
  - Otherwise refreshes timezone, checks `ScheduleFingerprint.isStillValid` (unless `force == true`), cancels stale alarms, schedules up to 7 calendar days (`DateTime(year, month, day + i)` for DST safety) of future prayers and Morning (`Fajr + 10m`) / Evening (`Asr + 10m`) Azkar, and saves the new `ScheduleFingerprint` to `CacheService`.

```mermaid
flowchart TD
    A["sync(location, selectedMethod, enablePrayers, enableAzkar, hijriOffset, force)"] --> B["Enqueue in _operationQueue (FIFO)"]
    B --> C{"location == null OR (!enablePrayers && !enableAzkar)?"}
    C -- "Yes" --> D["cancelRange(1000..1045 & 2000..2014) -> Clear ScheduleFingerprint"]
    C -- "No" --> E["refreshLocalTimezone() + compute effectiveMethod + read now"]
    E --> F{"!force AND cached ScheduleFingerprint != null?"}
    F -- "Yes" --> G{"isStillValid (distance < 20km, same method, TZ, toggles, offset, 3..7 days left)?"}
    G -- "Yes" --> H["Skip scheduling (keep existing OS alarms)"]
    G -- "No" --> I["Cancel 1000..1045 & 2000..2014"]
    F -- "No" --> I
    I --> J["For i = 0..6: date = DateTime(now.year, now.month, now.day + i)"]
    J --> K["Calculate prayers via AdhanService(..., hijriOffset)"]
    K --> L["Schedule future prayers (1000..) & Azkar (2000..) via scheduleZoned"]
    L --> M["Save updated ScheduleFingerprint to CacheService"]
```

---

## 4. `SettingsCubit` — Hydration, Resume Reconciliation & Toggles (`lib/pages/settings/cubits/settings_cubit.dart`)

- **What it does:** Loads cached settings on startup (`_init`), enforces both OS permission and cached-location invariants (alongside `android:allowBackup="false"` in `AndroidManifest.xml`), resets ON toggles if OS permissions are revoked externally on resume, prevents overlapping taps via `isBusy`/`_isToggling`, and schedules a 5-second test notification (`testNotificationId = 9999`).
- **What it takes:**
  - `scheduleNotifications({required UserLocation? location, bool force = false})`
  - `togglePrayerNotifications(bool value, {required UserLocation? location})`
  - `toggleMorningNightAzkar(bool value, {required UserLocation? location})`
  - `scheduleTestNotification()`
- **What it produces:** Emits updated `SettingsState` (including `isBusy`), updates `CacheService` (with rollback on scheduling errors), returns `NotificationToggleResult` (`updated`, `missingLocation`, `permissionDenied`, `busy`, `error`), and triggers `NotificationScheduler.sync(...)`.

```mermaid
flowchart TD
    A["App launch -> SettingsCubit._init() (isBusy=true)"] --> B["Read toggles, method, hijriOffset from CacheService"]
    B --> C{"checkPermissions() AND getUserLocation() != null?"}
    C -- "No" --> D["Set cached toggles OFF -> scheduler.cancelAll()"]
    C -- "Yes" --> E["Keep cached toggles"]
    D --> F["Emit SettingsState (isBusy=false) -> Complete _initCompleter"]
    E --> F
    F --> G["HomePage listener / resume calls scheduleNotifications(location, force: isManualRefresh)"]
```

```mermaid
flowchart TD
    A["User flips Prayer or Azkar toggle (value)"] --> B["Await _initCompleter.future & guard _isToggling (isBusy=true)"]
    B --> C{"value == true?"}
    C -- "Yes" --> D{"location != null?"}
    D -- "No" --> E["Return missingLocation (switch stays OFF)"]
    D -- "Yes" --> F{"requestPermissions() granted?"}
    F -- "No" --> G["Return permissionDenied (dialog guides to App Settings)"]
    F -- "Yes" --> H["Emit value -> Cache toggle -> scheduler.sync(force: true) (rollback on error)"]
    C -- "No (turning OFF)" --> H
    H --> I["Clear isBusy -> Return updated / error"]
```
