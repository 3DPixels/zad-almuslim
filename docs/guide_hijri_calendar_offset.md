# Guide: Hijri Calendar Offset (`-2` to `+2` Days) & Ramadan Sync

This guide explains how the Hijri calendar day offset works, why it shifts the input Gregorian calendar day rather than mutating the Hijri table directly, and how it interacts with `SummaryCard`, `AdhanService`, and `NotificationScheduler`.

**Key Files:**
- `lib/extensions/date_time_extensions.dart`
- `lib/services/cache_service.dart`
- `lib/data/models/schedule_fingerprint.dart`
- `lib/services/adhan_service.dart`
- `lib/services/notification_scheduler.dart`
- `lib/pages/settings/cubits/settings_cubit.dart`
- `lib/pages/settings/cubits/settings_state.dart`
- `lib/widgets/hijri_offset_dialog.dart`
- `lib/pages/settings/settings_view.dart`
- `lib/pages/home/widgets/summary_card.dart`
- `lib/pages/home/view.dart`

---

## 1. Before vs. After (What Changed & Why)

| Area | Old Behavior & Limitations | New Behavior & Improvement |
|---|---|---|
| **Fixed Hijri conversion** | `DateTime.toHijriString()` always called `HijriCalendar.fromDate(this)` directly using the Umm al-Qura astronomical table. If a user's country announced Ramadan or a new Hijri month ±1 or ±2 days differently by moon sighting, the displayed Hijri date could not be adjusted. | `toHijriCalendar({int offsetDays = 0})`, `toHijriString({int offsetDays = 0})`, and `isRamadan({int offsetDays = 0})` shift the Gregorian input by whole calendar days (`DateTime(year, month, day + offsetDays)`) before conversion, handling month/year boundaries cleanly and failing safely (`try/catch`) outside `hijri`'s 1937–2077 range. |
| **No Ramadan Umm al-Qura Isha link** | Even if someone adjusted the date visually, prayer times didn't reflect whether Ramadan started/ended earlier or later for `CalculationMethod.umm_al_qura`. | `SettingsCubit.updateHijriOffset` saves the clamped `-2..+2` offset to `CacheService`, triggers `HomePage`'s listener to call `PrayerTimesCubit.calculatePrayers()`, and forces `NotificationScheduler.sync(...)` with the new `hijriOffset` (which also updates `ScheduleFingerprint`). |
| **Guesswork in UI** | Users wouldn't know whether `+1` or `-1` matches their local announcement without switching back and forth to Home. | `HijriOffsetDialog` displays a live preview subtitle (`now.toHijriString(offsetDays: offset)`) under every choice (`-2`, `-1`, `0`, `+1`, `+2`). |

---

## 2. How the Feature Works

1. **Calendar-Day Shift (`lib/extensions/date_time_extensions.dart`):**
   - Adding/subtracting `offsetDays` inside `DateTime(year, month, day + offsetDays)` delegates month/year rollovers and leap years to Dart's calendar constructor, avoiding DST hour drift (`23h`/`25h` days).
   - `toHijriCalendar` configures Arabic localization (`HijriCalendar.setLocal('ar')`) and converts the shifted date.
   - `isRamadan` checks `toHijriCalendar(offsetDays: offsetDays).hMonth == 9`.
2. **Persistence & Clamping (`lib/services/cache_service.dart`):**
   - `cacheHijriOffset(int offset)` and `getHijriOffset()` store an integer under `'hijri_offset'`, always clamped to `[-2, 2]` (defaulting to `0`).
3. **Settings & Reactive Propagation:**
   - `SettingsCubit._init()` hydrates `hijriOffset` from `CacheService` on app launch.
   - Selecting an option in `HijriOffsetDialog` calls `SettingsCubit.updateHijriOffset(offset, location: location)`:
     1. Persists the clamped value to `CacheService`.
     2. Emits `SettingsState(hijriOffset: clamped)` → `SummaryCard` and `SettingsPage` update immediately.
     3. `HomePage`'s `BlocListener<SettingsCubit, SettingsState>` detects `previous.hijriOffset != current.hijriOffset` and calls `PrayerTimesCubit.calculatePrayers()` (re-evaluating Umm al-Qura Ramadan `+30m` Isha if applicable).
     4. If notifications are enabled and `location != null`, `SettingsCubit` calls `scheduleNotifications(location: location, force: true)` → `NotificationScheduler.sync(...)` checks/updates `ScheduleFingerprint.hijriOffset` and reschedules the 7-day batch.

---

## 3. Flowcharts

### Scenario A: User Changing Hijri Offset in Settings

```mermaid
flowchart TD
    A["User taps 'تعديل التاريخ الهجري' in SettingsPage"] --> B["HijriOffsetDialog.show(context) renders -2..+2 with live date previews"]
    B --> C["User picks offset (e.g., +1) -> Navigator.pop"]
    C --> D["SettingsCubit.updateHijriOffset(+1, location)"]
    D --> E["Clamp to -2..2 & CacheService.cacheHijriOffset(+1)"]
    E --> F["Emit new SettingsState(hijriOffset: +1)"]
    F --> G["SummaryCard updates displayed Hijri date immediately"]
    F --> H["HomePage BlocListener detects hijriOffset change -> PrayerTimesCubit.calculatePrayers()"]
    H --> I{"Method is umm_al_qura?"}
    I -- "Yes" --> J["Re-evaluate date.isRamadan(offsetDays: +1) -> update Isha (+30m if Ramadan)"]
    I -- "No" --> K["Other methods unaffected"]
    F --> L{"location != null AND notifications enabled?"}
    L -- "Yes" --> M["NotificationScheduler.sync(hijriOffset: +1, force: true) -> update ScheduleFingerprint"]
    L -- "No" --> N["Done"]
```

### Scenario B: Boundary Transition (`date.isRamadan(offsetDays: offset)`)

```mermaid
flowchart TD
    A["date.isRamadan(offsetDays: offset)"] --> B["adjusted = DateTime(date.year, date.month, date.day + offset)"]
    B --> C["HijriCalendar.fromDate(adjusted)"]
    C --> D{"Within 1937-2077 range?"}
    D -- "No (exception caught)" --> E["Return false safely (toHijriString returns '')"]
    D -- "Yes" --> F{"hMonth == 9?"}
    F -- "Yes (Ramadan)" --> G["Return true -> Umm al-Qura adds +30m to Isha"]
    F -- "No (Sha'ban / Shawwal)" --> H["Return false -> Umm al-Qura keeps Maghrib + 90m"]
```

---

## 4. Interaction With Other Features

- **Prayer Calculation (`docs/guide_prayer_calculation_and_methods.md`):** Feeds directly into `AdhanService.getPrayersForDate(..., hijriOffset: ...)` for today and tomorrow's Fajr/Isha.
- **Notifications (`docs/guide_notifications_and_scheduler.md`):** Included in `ScheduleFingerprint` (`hijriOffset` field) and forwarded into every day `i = 0..6` of `NotificationScheduler.sync(...)` so a Ramadan start/end boundary within the upcoming 7 days gets the exact right Isha alarm times.
- **UI (`lib/pages/home/widgets/summary_card.dart`, `lib/pages/settings/settings_view.dart`):** Both screens read `SettingsCubit.state.hijriOffset` reactively so the Hijri date stays consistent everywhere in the app.
