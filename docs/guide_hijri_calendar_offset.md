# Hijri Calendar & Day Offset (`-2` to `+2` Days)

**Key Files:**
- `lib/extensions/date_time_extensions.dart`
- `lib/widgets/hijri_offset_dialog.dart`
- `lib/pages/settings/cubits/settings_cubit.dart`
- `lib/pages/home/view.dart`
- `lib/services/adhan_service.dart`
- `lib/services/notification_scheduler.dart`

---

## 1. `HijriDateExtension` (`lib/extensions/date_time_extensions.dart`)

- **What it does:** Extends `DateTime` to convert Gregorian dates into Arabic `HijriCalendar` dates shifted by whole calendar days (`offsetDays`), format Arabic Hijri date strings, and detect whether a date falls in Ramadan (`hMonth == 9`).
- **What it takes:**
  - `toHijriCalendar({int offsetDays = 0})` → source `DateTime` + signed day offset (`-2..+2`).
  - `toHijriString({int offsetDays = 0})` → source `DateTime` + signed day offset.
  - `isRamadan({int offsetDays = 0})` → source `DateTime` + signed day offset.
- **What it produces:**
  - `toHijriCalendar` → localized Arabic `HijriCalendar` for `DateTime(year, month, day + offsetDays)`.
  - `toHijriString` → formatted string (`dd MMMM yyyy هـ`), or `''` safely if the date is outside `hijri`'s 1937–2077 range.
  - `isRamadan` → `true` if adjusted `hMonth == 9`, or `false` safely if out of range.

```mermaid
flowchart TD
    A["Call toHijriString / isRamadan with offsetDays"] --> B["adjusted = DateTime(year, month, day + offsetDays)"]
    B --> C["HijriCalendar.setLocal('ar') & fromDate(adjusted)"]
    C --> D{"Within hijri package 1937-2077 bounds?"}
    D -- "No (throws RangeError -> caught)" --> E["toHijriString returns '' / isRamadan returns false"]
    D -- "Yes" --> F["Format 'dd MMMM yyyy هـ' OR check hMonth == 9"]
```

---

## 2. `HijriOffsetDialog` (`lib/widgets/hijri_offset_dialog.dart`)

- **What it does:** Displays the radio-selection dialog in Settings for offsets `-2`, `-1`, `0` (default), `+1`, and `+2`, showing a live Arabic Hijri date preview under every option so users can match local moon-sighting announcements immediately.
- **What it takes:** `BuildContext` via `HijriOffsetDialog.show(context)` (reads `SettingsCubit.state.hijriOffset` and `PrayerTimesCubit.state.location`).
- **What it produces:** Calls `SettingsCubit.updateHijriOffset(offset, location: location)` and closes the dialog.

---

## 3. `SettingsCubit.updateHijriOffset` (`lib/pages/settings/cubits/settings_cubit.dart`)

- **What it does:** Persists the clamped Hijri offset (`-2..+2`), notifies the UI so Home and Settings cards update immediately, recalculates prayers (in case Umm al-Qura Ramadan `+30m` Isha crosses a month boundary), and reschedules pending notifications if enabled.
- **What it takes:** `(int offset, {required UserLocation? location})`.
- **What it produces:**
  - Writes clamped `offset` to `CacheService.cacheHijriOffset(offset)`.
  - Emits `SettingsState(hijriOffset: offset)`.
  - Triggers `HomePage` `BlocListener` → `PrayerTimesCubit.calculatePrayers()`.
  - Calls `scheduleNotifications(location: location, force: true)` when `location != null` and at least one notification toggle is ON, updating `ScheduleFingerprint.hijriOffset`.

```mermaid
flowchart TD
    A["User picks offset in HijriOffsetDialog (-2..+2)"] --> B["SettingsCubit.updateHijriOffset(offset, location)"]
    B --> C["Await _initCompleter.future & CacheService.cacheHijriOffset(offset)"]
    C --> D["Emit SettingsState(hijriOffset: offset)"]
    D --> E["SummaryCard & SettingsPage update displayed Hijri date"]
    D --> F["HomePage BlocListener detects hijriOffset change -> PrayerTimesCubit.calculatePrayers()"]
    F --> G{"Effective method == umm_al_qura?"}
    G -- "Yes" --> H["Re-check date.isRamadan(offsetDays: hijriOffset) for Isha +30m"]
    G -- "No" --> I["Other methods unchanged"]
    D --> J{"location != null AND any notification toggle ON?"}
    J -- "Yes" --> K["scheduleNotifications(force: true) -> NotificationScheduler.sync(hijriOffset, force: true)"]
    J -- "No" --> L["Done"]
```
