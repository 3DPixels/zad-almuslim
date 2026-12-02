# Guide: Prayer Calculation, Auto Country Methods, High-Latitude Rules & Countdown

This guide explains how prayer times are calculated locally via `AdhanService`, how calculation methods are chosen automatically or manually, how high-latitude and Ramadan rules work, and how the Home countdown timer stays synchronized.

**Key Files:**
- `lib/services/adhan_service.dart`
- `lib/widgets/calculation_method_dialog.dart`
- `lib/pages/home/cubits/prayer_times_cubit.dart`
- `lib/pages/home/models/prayer_time_model.dart`
- `lib/pages/home/widgets/time_remaining_container.dart`
- `lib/pages/home/view.dart`
- `lib/pages/settings/settings_view.dart`
- `lib/pages/settings/cubits/settings_cubit.dart`

---

## 1. Before vs. After (What Changed & Why)

| Area | Old Behavior & Root Cause of Bugs | New Behavior & Improvement |
|---|---|---|
| **Country substring collisions** | `getAutoMethodForCountry(String country)` checked `.contains('us')` and `.contains('uk')`. `'us'` falsely matched **Australia, Austria, Russia, Cyprus, Belarus, Mauritius** (giving ISNA times 15–30+ mins off), `'uk'` matched **Ukraine**, and `'إمارات'` missed `'الامارات'`. | Primary exact `switch` on ISO 3166-1 alpha-2 `countryCode` (`EG`, `SA`, `AE`, `GB`, `AU`, `US`, etc.) sourced from `Placemark.isoCountryCode` or `PresetCountry.code`, with `muslim_world_league` default. Zero regex or substring collisions. |
| **High-latitude summer twilight** | `adhan` defaulted to `middle_of_the_night` globally. Above `48°` latitude (UK, Northern Europe, Canada), summer twilight persists past `18°`, making Fajr/Isha unreliable or overly pushed toward midnight. | Automatically sets `HighLatitudeRule.seventh_of_the_night` when `lat.abs() >= 48.0°` and `HighLatitudeRule.middle_of_the_night` below `48°`. |
| **Umm al-Qura Ramadan `+30m` Isha** | `CalculationMethod.umm_al_qura` uses `Maghrib + 90m` all year in `adhan` (not adding Saudi Arabia's official Ramadan `+30m` → `120m` shift). | When `method == CalculationMethod.umm_al_qura` and `date.isRamadan(offsetDays: hijriOffset)`, applies `PrayerAdjustments(isha: 30)`. |
| **Unwired Calculation Method UI** | `SettingsPage`'s `"طريقة الحساب"` row was commented out; `CalculationMethodDialog` didn't persist to disk or reschedule notifications; `moon_sighting_committee` fell through to `'أخرى'`. | Exhaustive `getMethodName` adds `'لجنة رؤية الهلال'`; Settings row is active; `SettingsCubit.updateCalculationMethod` persists to `CacheService`, emits state, and reschedules notifications (`force: true`). |
| **Complex `calculatePrayers` overrides** | Previously needed `selectedMethod` & `useAutoMethod` flags to fight async cache races when resetting back to Auto. | `SettingsCubit` writes to `CacheService` first (`< 1ms`) and emits; `HomePage`'s `BlocListener<SettingsCubit, SettingsState>` calls zero-arg `PrayerTimesCubit.calculatePrayers()`, which always reads `CacheService` as single source of truth. |
| **Timer build-phase crash & `-1` index** | `TimeRemainingContainer` called `onTimerComplete` synchronously inside `initState`/`didUpdateWidget` (risking `setState/markNeedsBuild called during build`), and `PrayerTimesCubit` indexed `allPrayers[activeListIndex]` without bounds checking. | `_notifyCompletionSafely()` defers `onTimerComplete` via `WidgetsBinding.instance.addPostFrameCallback` guarded by `_completionNotified`, and `PrayerTimesCubit` checks `idx >= 0 && idx < allPrayers.length`. |

---

## 2. ISO-2 Auto Method Mapping

| ISO-2 Country Codes | `CalculationMethod` | Arabic Name |
|---|---|---|
| `EG`, `SD`, `LY`, `SY`, `LB`, `PS`, `IQ`, `JO` | `egyptian` | الهيئة العامة المصرية للمساحة |
| `SA`, `YE`, `BH`, `OM` | `umm_al_qura` | جامعة أم القرى |
| `AE` | `dubai` | دبي (الإمارات) |
| `QA` | `qatar` | قطر |
| `KW` | `kuwait` | الكويت |
| `TR` | `turkey` | رئاسة الشؤون الدينية التركية |
| `PK`, `AF`, `IN`, `BD`, `LK`, `NP` | `karachi` | جامعة العلوم الإسلامية بكراتشي |
| `SG`, `MY`, `ID`, `BN` | `singapore` | سنغافورة |
| `US`, `CA` | `north_america` | ISNA (أمريكا الشمالية) |
| `IR` | `tehran` | جامعة طهران |
| All others (`GB`, `FR`, `DE`, `MA`, `AU`, `null`, etc.) | `muslim_world_league` | رابطة العالم الإسلامي |

---

## 3. Flowcharts

### Scenario A: `AdhanService.getPrayersForDate(...)` Calculation Pipeline

```mermaid
flowchart TD
    A["getPrayersForDate(lat, lng, date, countryCode, selectedMethod, hijriOffset)"] --> B{"selectedMethod != null?"}
    B -- "Yes" --> C["Use user-selected CalculationMethod"]
    B -- "No (Auto)" --> D["getAutoMethodForCountry(countryCode) -> ISO-2 switch"]
    C --> E["Load method.getParameters()"]
    D --> E
    E --> F{"abs(lat) >= 48.0?"}
    F -- "Yes" --> G["highLatitudeRule = seventh_of_the_night"]
    F -- "No" --> H["highLatitudeRule = middle_of_the_night"]
    G --> I{"method == umm_al_qura AND date.isRamadan(hijriOffset)?"}
    H --> I
    I -- "Yes" --> J["adjustments = PrayerAdjustments(isha: 30)"]
    I -- "No" --> K["Keep default adjustments"]
    J --> L["Return PrayerTimes(Coordinates, DateComponents, params)"]
    K --> L
```

### Scenario B: Changing Calculation Method in Settings

```mermaid
flowchart TD
    A["User taps 'طريقة الحساب' in SettingsPage"] --> B["CalculationMethodDialog.show(context)"]
    B --> C["User picks Auto (null) or a specific method -> Navigator.pop"]
    C --> D["SettingsCubit.updateCalculationMethod(value, location)"]
    D --> E["CacheService.cacheCalculationMethod(value) (< 1ms)"]
    E --> F["Emit new SettingsState"]
    F --> G["HomePage BlocListener<SettingsCubit> detects method change -> calculatePrayers()"]
    G --> H["Home SummaryCard & countdown update immediately"]
    F --> I{"location != null AND notifications enabled?"}
    I -- "Yes" --> J["NotificationScheduler.sync(force: true) -> reschedule 7 days"]
    I -- "No" --> K["Done"]
```

### Scenario C: Prayer State & `TimeRemainingContainer` Rollover

```mermaid
flowchart TD
    A["PrayerTimesCubit._buildStateWithPrayers()"] --> B{"currentPrayer != none/sunrise AND < 25m elapsed?"}
    B -- "Yes (Iqamah window)" --> C["isPostAdhan = true, timerTarget = currentPrayerTime ('منذ الأذان')"]
    B -- "No" --> D{"nextPrayer == Prayer.none (After Isha)?"}
    D -- "Yes" --> E["Compute tomorrow Fajr -> timerTarget = tomorrow.fajr, all isPassed = false"]
    D -- "No" --> F["timerTarget = timeForPrayer(nextPrayer), prior slots isPassed = true"]
    C --> G["TimeRemainingContainer ticks 1s (leaf rebuild only)"]
    E --> G
    F --> G
    G --> H{"Window / countdown finished?"}
    H -- "Yes" --> I["_notifyCompletionSafely -> addPostFrameCallback -> calculatePrayers()"]
    I --> A
```

---

## 4. Interaction With Other Features

- **Hijri Offset (`docs/guide_hijri_calendar_offset.md`):** `AdhanService.getPrayersForDate` uses `hijriOffset` when evaluating `date.isRamadan(...)` for Umm al-Qura's `+30m` Isha rule.
- **Notifications (`docs/guide_notifications_and_scheduler.md`):** `NotificationScheduler.sync(...)` calls the exact same `AdhanService.getAutoMethodForCountry` and `AdhanService.getPrayersForDate`, ensuring scheduled alarms always match the Home screen.
- **Location (`docs/guide_location_and_manual_picker.md`):** Both GPS (`Placemark.isoCountryCode`) and manual selection (`PresetCountry.code`) feed `countryCode` seamlessly into `AdhanService`.
