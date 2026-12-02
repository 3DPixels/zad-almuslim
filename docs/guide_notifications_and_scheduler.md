# Guide: Local Notifications, `ScheduleFingerprint` & `NotificationScheduler`

This guide documents how prayer and morning/evening Azkar local notifications are synchronized, deduplicated, and protected against race conditions, DST shifts, and permission errors.

**Key Files:**
- `lib/data/models/schedule_fingerprint.dart`
- `lib/services/notification_service.dart`
- `lib/services/notification_scheduler.dart`
- `lib/pages/settings/cubits/settings_cubit.dart`
- `lib/pages/settings/cubits/settings_state.dart`
- `lib/pages/home/view.dart`

---

## 1. Before vs. After (What Changed & Why)

| Area | Old Behavior & Root Cause of Bugs | New Behavior & Improvement |
|---|---|---|
| **Incomplete skip check (`ScheduleFingerprint`)** | Old code only checked `distance < 20 km` and `lastDate.difference(now).inDays in 3..7` using scattered keys (`last_scheduled_date`, `sched_lat`, `sched_lng`). Changing calculation method, resolving country from offline `'غير معروف'` to `'مصر'` within 20 km, changing timezone, or changing Hijri offset did **not** invalidate the cache → **stale wrong alarms stayed for up to 4 days.** | Replaced with a single JSON `ScheduleFingerprint` tracking `lastScheduledDate` (`yyyy-MM-dd`), coordinates, `effectiveMethodName`, `timezone`, `prayersEnabled`, `azkarEnabled`, and `hijriOffset`. Any mismatch immediately triggers rescheduling. |
| **DST day-shift / duplicate bug** | Old loop used `now.add(Duration(days: i))` (which adds `24 * i` hours) and stored full `toIso8601String()` timestamps. Across a 25h Fall-Back or 23h Spring-Forward DST transition near midnight, `now.add(24h)` could land twice on the same calendar day or skip a day, and `.inDays` truncated `5d 23h` to `5`. | Loop constructs calendar dates via `DateTime(now.year, now.month, now.day + i)` (immune to 23h/25h days), and `ScheduleFingerprint.isStillValid` compares UTC-normalized calendar dates (`DateTime.utc(y, m, d)`). |
| **Shared metadata wiped by single toggle** | `_cancelAllPrayersInternal()` called `clearScheduleMeta()`, wiping metadata even while Morning/Night Azkar remained enabled. | Unified `NotificationScheduler.sync(...)` manages both ranges (`1000..1045` prayers, `2000..2014` Azkar) and updates `ScheduleFingerprint` atomically with exact `prayersEnabled` / `azkarEnabled` flags. |
| **Timezone crash & stale travel offset** | `NotificationService.init()` called `tz.getLocation(tzInfo.identifier)` once with no `try/catch`—unrecognized OEM aliases crashed `main()`, and traveling across timezones left `tz.local` stale. | Added `refreshLocalTimezone()` (called in `init()` and inside every `sync()`) with a `try/catch` fallback to `UTC` (preserving exact epoch firing instants without crashing). |
| **Permission & exact-alarm exceptions** | Rapidly tapping both notification switches threw `PlatformException(permissionRequestInProgress)`. `zonedSchedule` had no fallback if `SCHEDULE_EXACT_ALARM` was revoked mid-session. | Added `_isRequestingPermissions` re-entrancy guard in `requestPermissions()`, and `exact_alarms_not_permitted` fallback to `AndroidScheduleMode.inexactAllowWhileIdle` in `scheduleZoned()`. |
| **Scheduling without location** | Could schedule fallback Riyadh alarms when GPS failed on first launch. | Strictly exits, cancels ranges, and clears `ScheduleFingerprint` whenever `location == null` (or both toggles are OFF). |

---

## 2. How the Feature Works

1. **Startup Hydration (`SettingsCubit._init`):**
   - Loads `prayerNotifications`, `morningNightAzkarNotifications`, `selectedCalculationMethod`, and `hijriOffset` from `CacheService`.
   - Quietly checks OS permissions (`areNotificationsEnabled` && `canScheduleExactNotifications`). If revoked outside the app, turns toggles OFF in cache and calls `_scheduler.cancelAll()`.
   - Completes `_initCompleter` so any early `scheduleNotifications()` call waits until real disk preferences are loaded.
2. **Serialized Operation Queue (`NotificationScheduler._enqueue`):**
   - Every `sync(...)` and `cancelAll()` call chains onto `_operationQueue` using a `Completer<T>` with isolated `try/catch` error forwarding, guaranteeing overlapping GPS updates, toggle switches, and method changes execute strictly one after another without colliding.
3. **7-Day Budget (`<= 56` Notifications):**
   - Schedules 7 consecutive calendar days: max `7 * 6 = 42` prayers (`1000..1041`) + max `7 * 2 = 14` Azkar (`2000..2013`) = **56 notifications max** (within iOS's 64-notification limit and OEM Android alarm limits).
   - Increments `prayerIdCounter++` / `azkarIdCounter++` before skipping past times on day 0 (`if (!time.isAfter(now)) continue;`) so slot IDs remain deterministic.

---

## 3. Flowcharts

### Scenario A: `NotificationScheduler.sync(...)` Decision Flow

```mermaid
flowchart TD
    A["Call sync(location, selectedMethod, enablePrayers, enableAzkar, hijriOffset, force)"] --> B["Enqueue in _operationQueue (FIFO)"]
    B --> C{"location == null OR (!enablePrayers && !enableAzkar)?"}
    C -- "Yes" --> D["Cancel 1000..1045 & 2000..2014 -> Clear ScheduleFingerprint"]
    C -- "No" --> E["refreshLocalTimezone() + compute effectiveMethod + read now"]
    E --> F{"!force AND existing ScheduleFingerprint != null?"}
    F -- "Yes" --> G{"Valid? (distance < 20km, same method, TZ,\ntoggles, hijriOffset, 3..7 UTC days left)"}
    G -- "Yes" --> H["Skip scheduling (no OS alarm churn)"]
    G -- "No" --> I["Cancel 1000..1045 & 2000..2014"]
    F -- "No" --> I
    I --> J["Loop i = 0..6: DateTime(now.year, now.month, now.day + i)"]
    J --> K["Schedule future prayers (1000..) & Azkar (2000..)"]
    K --> L["scheduleZoned: exactAllowWhileIdle -> fallback inexact if revoked"]
    L --> M["Cache new ScheduleFingerprint (lastDay = today + 6)"]
```

### Scenario B: Settings Toggles & Permission Guard

```mermaid
flowchart TD
    A["User flips Prayer or Azkar Switch in SettingsPage"] --> B{"Turning ON AND location == null?"}
    B -- "Yes" --> C["Show AppDialog 'الموقع مطلوب' (GPS or Manual Picker)"]
    B -- "No" --> D["SettingsCubit.toggle...(val, location: location)"]
    D --> E{"val == true?"}
    E -- "Yes" --> F["requestPermissions() (guarded by _isRequestingPermissions)"]
    F -- "Denied" --> G["Return false (switch stays OFF)"]
    F -- "Granted" --> H["Emit true -> Cache toggle -> sync(force: true)"]
    E -- "No (Turning OFF)" --> I["Emit false -> Cache false -> sync(force: true)\n(cancels disabled range, keeps other toggle if ON)"]
```

---

## 4. Interaction With Other Features

- **Location (`docs/guide_location_and_manual_picker.md`):** `HomePage` listens for settled non-null `UserLocation` changes and calls `SettingsCubit.scheduleNotifications(..., force: state.isManualRefresh)`. Pull-to-refresh passes `force: true` as a glitch recovery reset.
- **Prayer Calculation & Hijri Offset (`docs/guide_prayer_calculation_and_methods.md`, `docs/guide_hijri_calendar_offset.md`):** Changing `selectedCalculationMethod` or `hijriOffset` in `SettingsCubit` persists the new value, forces `NotificationScheduler.sync(force: true)`, and updates `ScheduleFingerprint` so scheduled times always match displayed times.
