# Prayer Calculation, Methods & Countdown

**Key Files:**
- `lib/services/adhan_service.dart`
- `lib/pages/home/cubits/prayer_times_cubit.dart`
- `lib/widgets/calculation_method_dialog.dart`
- `lib/pages/home/widgets/time_remaining_container.dart`
- `lib/extensions/date_time_extensions.dart`

---

## 1. `AdhanService` (`lib/services/adhan_service.dart`)

- **What it does:** Resolves the regional Islamic calculation authority by ISO-2 country code, configures high-latitude rules and Ramadan Umm al-Qura Isha adjustments, and computes local astronomical prayer times using `adhan`.
- **What it takes:**
  - `getAutoMethodForCountry(String? countryCode)` → optional 2-letter ISO 3166-1 alpha-2 country code (from `Placemark.isoCountryCode` or `PresetCountry.code`).
  - `getCalcMethodName(CalculationMethod method)` → any `CalculationMethod` enum value.
  - `getPrayersForDate(double lat, double lng, DateTime date, {String? countryCode, CalculationMethod? selectedMethod, int hijriOffset = 0})` → coordinates, target local calendar date, optional country code, optional manual override (`null` = Auto), and Hijri day offset (`-2..+2`).
- **What it produces:**
  - `getAutoMethodForCountry` → deterministic `CalculationMethod` (defaults to `muslim_world_league` when `null` or unmapped).
  - `getCalcMethodName` → localized Arabic display string for UI dialogs/settings (covers all `CalculationMethod.values`, including `moon_sighting_committee` = `'لجنة رؤية الهلال'`).
  - `getPrayersForDate` → `PrayerTimes` instance containing `fajr`, `sunrise`, `dhuhr`, `asr`, `maghrib`, and `isha`.

### Auto Country-to-Method Mapping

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
| All other codes / `null` / invalid | `muslim_world_league` | رابطة العالم الإسلامي |

```mermaid
flowchart TD
    A["getPrayersForDate(lat, lng, date, countryCode, selectedMethod, hijriOffset)"] --> B{"selectedMethod != null?"}
    B -- "Yes" --> C["Use selectedMethod"]
    B -- "No (Auto mode)" --> D["getAutoMethodForCountry(countryCode)"]
    C --> E["Load method.getParameters()"]
    D --> E
    E --> F{"abs(lat) >= 48.0?"}
    F -- "Yes" --> G["highLatitudeRule = seventh_of_the_night"]
    F -- "No" --> H["highLatitudeRule = middle_of_the_night"]
    G --> I{"method == umm_al_qura AND date.isRamadan(offsetDays: hijriOffset)?"}
    H --> I
    I -- "Yes" --> J["adjustments = PrayerAdjustments(isha: 30)"]
    I -- "No" --> K["Keep default adjustments"]
    J --> L["Return PrayerTimes(Coordinates, DateComponents.from(date), params)"]
    K --> L
```

---

## 2. `PrayerTimesCubit` — Calculation & Prayer Window (`lib/pages/home/cubits/prayer_times_cubit.dart`)

- **What it does:** Reads the active calculation method override and Hijri offset from `CacheService`, builds the 6-item UI prayer list (`fajr`..`isha`) formatted with `DateTime.format12Hour()`, and calculates active/passed flags, 25-minute post-Adhan Iqamah windows, and tomorrow's Fajr rollover after Isha.
- **What it takes:**
  - `calculatePrayers()` → reads `state.location`, `CacheService.getCalculationMethod()`, and `CacheService.getHijriOffset()`.
- **What it produces:**
  - Emits `PrayerTimesState` with `prayers`, `timerTarget`, `isPostAdhan`, `currentPrayerIndex`, and `currentPrayerName`. (Does nothing if `state.location == null`.)

```mermaid
flowchart TD
    A["calculatePrayers() -> _buildStateWithPrayers()"] --> B["Compute todayPrayers + determine currentPrayer & nextPrayer"]
    B --> C{"currentPrayer != none AND != sunrise?"}
    C -- "Yes" --> D{"now - currentTime < 25 mins?"}
    D -- "Yes" --> E["isPostAdhan = true, timerTarget = currentTime, active slot flagged"]
    D -- "No" --> F["isPostAdhan = false"]
    C -- "No" --> F
    F --> G{"nextPrayer == Prayer.none (after Isha)?"}
    G -- "Yes" --> H["Compute tomorrow Fajr -> timerTarget = tomorrow.fajr, all isPassed = false"]
    G -- "No" --> I["timerTarget = timeForPrayer(nextPrayer), mark prior slots isPassed = true"]
    E --> J["Emit updated PrayerTimesState"]
    H --> J
    I --> J
```

---

## 3. `CalculationMethodDialog` & `TimeRemainingContainer` (`lib/widgets/calculation_method_dialog.dart`, `lib/pages/home/widgets/time_remaining_container.dart`)

- **`CalculationMethodDialog`:**
  - **What it does:** Lets the user pick **Auto** (`null`) or any explicit `CalculationMethod` (except `other`) in Settings.
  - **What it takes / produces:** Calls `SettingsCubit.updateCalculationMethod(value, location: location)`, which saves to `CacheService`, emits `SettingsState` (triggering `HomePage` to call `PrayerTimesCubit.calculatePrayers()`), and force-syncs notifications if enabled.
- **`TimeRemainingContainer`:**
  - **What it does:** Runs a 1-second leaf `Timer.periodic` countdown (until next Adhan) or count-up (during the 25-min post-Adhan Iqamah window).
  - **What it takes / produces:** Takes `targetTime`, `isPostAdhan`, and `onTimerComplete`; defers `onTimerComplete` via `WidgetsBinding.instance.addPostFrameCallback` guarded by `_completionNotified` so triggering recalculation never mutates state synchronously during widget build.

```mermaid
flowchart TD
    A["User picks method in CalculationMethodDialog"] --> B["SettingsCubit.updateCalculationMethod(method, location)"]
    B --> C["CacheService.cacheCalculationMethod(method)"]
    C --> D["Emit updated SettingsState"]
    D --> E["HomePage BlocListener calls PrayerTimesCubit.calculatePrayers()"]
    D --> F{"location != null AND notifications enabled?"}
    F -- "Yes" --> G["SettingsCubit.scheduleNotifications(force: true)"]
    F -- "No" --> H["Done"]
```
