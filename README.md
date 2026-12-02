# Zad Al-Muslim (زاد المسلم)

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%5E3.10.0-0175C2?logo=dart&logoColor=white)
![State Management](https://img.shields.io/badge/State-BLoC%20%2F%20Cubit-blue)
![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)
![Offline First](https://img.shields.io/badge/Calculation-Offline--First-brightgreen)

An **offline-first Arabic Islamic companion app** built with Flutter (`1.0.1+4`). Zad Al-Muslim calculates accurate local prayer times astronomically on-device, schedules timezone-aware prayer and Azkar reminders without relying on remote APIs, tracks daily Azkar progress, and organizes mood-based supplications and special prayer guides in a clean dark-themed Arabic interface.

*By Ammar Ismail*

---

## Main Features

- **Offline Prayer Times & Live Countdown**
  - Computes all 6 daily prayer markers (*Fajr, Sunrise, Dhuhr, Asr, Maghrib, Isha*) locally using astronomical formulas via `adhan`—zero prayer-time API calls.
  - Highlights the active prayer, displays a live countdown to the next Adhan, and tracks a **25-minute post-Adhan Iqamah window** before rolling into the next day's Fajr after Isha.
- **Flexible Location Resolution (GPS + Worldwide Manual Picker)**
  - Resolves coordinates via device GPS (`geolocator`) and reverse geocoding (`geocoding`), caching the resolved city locally for instant startup on subsequent launches.
  - Includes a built-in **offline worldwide city/country picker** (`PresetLocationsRepo`) with Arabic text normalization (hamza/alef/taa-marbuta/tashkeel-insensitive search).
  - Never falls back silently to wrong default coordinates—if GPS is unavailable on first launch, prompts the user clearly to enable location or select a city manually, with a distinct manual-location indicator and one-tap switch back to GPS anytime.
- **Hijri Calendar & Day Offset (`-2` to `+2` Days)**
  - Displays the localized Arabic Hijri date alongside the Gregorian calendar date.
  - Supports a manual **Hijri day adjustment (`-2..+2`)** in Settings with live date preview, propagating automatically to the Home summary card, Ramadan detection, and scheduled notifications.
- **Local Prayer & Azkar Notifications**
  - Schedules a rolling **7-day window** (`<= 56` alarms total: up to `42` prayer alerts and `14` morning/evening Azkar alerts) using exact Android alarms with automatic inexact fallback if exact-alarm permission is revoked mid-session.
  - Protected against race conditions, DST day shifts, and redundant rescheduling via a serialized FIFO queue and `ScheduleFingerprint` validation.
- **Daily Azkar with Progress Tracking**
  - Covers 5 categories: **Morning (أذكار الصباح)**, **Evening (أذكار المساء)**, **After Prayer (أذكار بعد الصلاة)**, **Before Sleep (أذكار النوم)**, and **Upon Waking (أذكار الاستيقاظ)**.
  - Supports interactive card/list views and persists daily completion progress locally via `AzkarCacheService`.
- **Mood-Based Duas (أدعية حسب الشعور)**
  - Organizes Qur'anic and Sunnah supplications across **13 emotional states** (*Anger, Anxiety, Sadness, Confusion, Regret, Exhaustion, Desire, Envy, Contentment, Injustice, Debt, Distress, Healing*) with Arabic tag search.
- **Special Prayer Guides (عبادات)**
  - Step-by-step guides, rak'ah counts, and important duas for **11 prayers**: *Witr, Duha, Janazah, Jumu'ah, Eid, Kusuf (Solar Eclipse), Khusuf (Lunar Eclipse), Istisqa, Istikhara, Taraweeh,* and *Sunnah Rawatib*.

---

## Prayer Calculation & Adjustment Rules

All prayer calculations live in [`AdhanService`](lib/services/adhan_service.dart) (`lib/services/adhan_service.dart`) and adjust dynamically using location, coordinates, user settings, and the Hijri calendar:

### 1. Calculation Method Selection (Auto by ISO-2 Code or Manual Override)
- **Manual Override:** Users can pick any supported calculation method from **Settings → طريقة الحساب** (`CalculationMethodDialog`), or select **Auto (تلقائي حسب الدولة)** to clear the override (`null`).
- **Automatic Country Mapping:** In Auto mode, `AdhanService.getAutoMethodForCountry(countryCode)` maps normalized ISO 3166-1 alpha-2 codes (`Placemark.isoCountryCode` or `PresetCountry.code`) deterministically without substring collisions:

| ISO-2 Country Codes | Calculation Method | Authority / Label |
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
| All other codes / `null` / unknown | `muslim_world_league` | رابطة العالم الإسلامي |

### 2. High-Latitude Twilight Rule (`|latitude| >= 48.0°`)
At latitudes **`>= 48.0°` North or South** (e.g., UK, Northern Europe, Canada), summer twilight can persist all night so the sun never reaches standard Fajr/Isha depression angles:
- **`|lat| >= 48.0°`** → sets `HighLatitudeRule.seventh_of_the_night`.
- **`|lat| < 48.0°`** → keeps `HighLatitudeRule.middle_of_the_night`.

### 3. Umm al-Qura Ramadan `+30 min` Isha Adjustment
Following the official Saudi Umm al-Qura calendar rule, whenever the effective method resolves to `CalculationMethod.umm_al_qura` **and** `date.isRamadan(offsetDays: hijriOffset)` is `true` (Hijri month `9`), `AdhanService` automatically applies `PrayerAdjustments(isha: 30)` so Isha shifts from **Maghrib + 90m** to **Maghrib + 120m**.

### 4. Hijri Calendar Day Offset (`-2..+2`)
Because official moon-sighting declarations may differ by 1–2 days from the tabular Umm al-Qura calendar (`hijri` package), users can configure `hijriOffset` (`-2`, `-1`, `0`, `+1`, `+2`) in Settings. Both Home display formatting (`SummaryCard`) and prayer/notification Ramadan checks use this shared offset.

---

## How It Runs (Architecture & Project Structure)

### Tech Stack
- **State Management:** `flutter_bloc`, `equatable`
- **Astronomy & Dates:** `adhan`, `hijri`, `timezone`, `flutter_timezone`, `intl`
- **Location & Maps Data:** `geolocator`, `geocoding`, offline `PresetLocationsRepo`
- **Notifications & Storage:** `flutter_local_notifications`, `shared_preferences` (`SharedPreferencesWithCache`)
- **UI & Utilities:** `animations`, `flutter_animate`, `flutter_svg`, `reel_text`, `package_info_plus`, `share_plus`, `url_launcher`

### Project Structure

```text
lib/
├── main.dart                         # App bootstrap (CacheService, NotificationService, MultiBlocProvider, RTL & text-scale clamp)
├── data/
│   ├── models/                       # UserLocation, PresetCountry/City, ScheduleFingerprint, DuaModel
│   └── repos/                        # Offline cities, azkar (5 repos), mood categories, duas, prayer guides
├── extensions/                       # Arabic text normalization, Hijri + offset & 12h formatting, number helpers
├── l10n/                             # Arabic localization config & generated delegates
├── pages/
│   ├── main_page.dart                # Bottom NavigationBar + PageView shell (Home, Prayers, Settings)
│   ├── home/                         # PrayerTimesCubit, summary card, countdown, Azkar & mood entry grids
│   ├── azkar/                        # AzkarCubit, daily progress persistence, card/list readers, completion page
│   ├── moods/                        # Mood filter cards, search, dua cards & detail bottom sheet
│   ├── prayers/                      # Special prayer guides carousel, grid, and step-by-step details
│   └── settings/                     # SettingsCubit, SettingsPage, developer profile, Changelog bottom sheet
├── services/                         # AdhanService, CacheService, AzkarCacheService, LocationService, NotificationService, NotificationScheduler
├── utils/                            # Dark theme, colors, fonts, icons/images, enums, URL launcher helper
└── widgets/                          # AppDialog, LocationPickerSheet, CalculationMethodDialog, HijriOffsetDialog, DuaCard
docs/                                 # Feature architecture guides (with Mermaid flowcharts), privacy policy, terms
test/                                 # Pure-Dart unit tests for cubits, extensions, repos, and services
```

### Runtime & State Flow
1. **Startup (`lib/main.dart`):** Initializes `CacheService` (`SharedPreferencesWithCache`) and `NotificationService` (timezone DB + Android channel initialization), then registers `PrayerTimesCubit` and `SettingsCubit` (`lazy: false`).
2. **State Coordination (`lib/pages/home/view.dart`):**
   - `CacheService` acts as the **single synchronous source of truth** for cached location, calculation method override, Hijri offset, notification toggles, and `ScheduleFingerprint`.
   - `HomePage` listens to both cubits via `BlocListener`:
     - Settled non-null `PrayerTimesState.location` updates trigger `SettingsCubit.scheduleNotifications(...)`.
     - Changes in `SettingsState.selectedCalculationMethod` or `SettingsState.hijriOffset` trigger `PrayerTimesCubit.calculatePrayers()`.
   - When the app returns from background (`AppLifecycleState.resumed`), `HomePage` notifies `PrayerTimesCubit.onAppResumed()` to recover stalled location fetches or re-evaluate prayer day rollovers.
3. **Notification Deduplication & Queue (`lib/services/notification_scheduler.dart`):**
   - All `sync()` and `cancelAll()` requests flow sequentially through a FIFO `_operationQueue`.
   - When `force == false`, `ScheduleFingerprint.isStillValid(...)` skips redundant OS alarm churn if coordinates moved `< 20 km`, method/timezone/toggles/Hijri offset are unchanged, and `3..7` UTC calendar days remain scheduled.

### Technical Guides (`docs/`)
Detailed architecture docs and Mermaid flowcharts live in `docs/`:
- [Caching, `ScheduleFingerprint` & App Architecture](docs/guide_caching_and_architecture.md)
- [Location Resolution & Offline Worldwide Manual Picker](docs/guide_location_and_manual_picker.md)
- [Prayer Calculation, Auto Country Methods & High-Latitude Rules](docs/guide_prayer_calculation_and_methods.md)
- [Hijri Calendar Offset (`-2..+2`) & Ramadan Rule Integration](docs/guide_hijri_calendar_offset.md)
- [Local Notifications & `NotificationScheduler`](docs/guide_notifications_and_scheduler.md)

---

## Getting Started

### Prerequisites
- **Flutter SDK** (stable channel compatible with Dart **`^3.10.0`**)
- **Android Studio / Android SDK** (`compileSdk = 37`, `targetSdk = 37`, **Java 17**, core library desugaring enabled)

### Setup & Run
```bash
# 1. Install dependencies
flutter pub get

# 2. Run on a connected Android device or emulator
flutter run
```

### Static Analysis & Unit Tests
```bash
# Run analyzer checks
flutter analyze

# Run the full unit test suite (pure-Dart unit tests with in-memory CacheService)
flutter test
```

### Building a Release AppBundle (Google Play)
Make sure release signing credentials exist in `android/key.properties` (excluded from Git), then run the interactive release script:
```bash
./release.sh
```
`release.sh` automatically increments the Play Store `versionCode` in `pubspec.yaml`, validates the semantic version (`Major.Minor.Patch`), and runs `flutter build appbundle`.

---

## Upcoming Features (Roadmap)

Tracked alongside [`lib/pages/settings/changelog_sheet.dart`](lib/pages/settings/changelog_sheet.dart):
- [ ] Qibla direction compass
- [ ] Dedicated Qur'anic & Prophetic Duas section
- [ ] Custom pre/post Adhan reminder offsets
- [ ] Audio playback for Azkar with auto-repeat & speed control
- [ ] Additional languages (multi-language localization)
- [ ] Interactive digital Tasbih (سبحة إلكترونية)
- [ ] Custom Adhan notification sound selection
- [ ] Additional Sunnah reminders (e.g., Salawat on Friday)
- [ ] Islamic events & white-days (الأيام القمرية) / Ramadan calendar view

---

## Developer TODOs

- [ ] Convert page transitions to `OpenContainer` (`animations`) and add `Hero` tags.
- [ ] Investigate why navigating back into `MainPage` redirects to Home on newer Android versions with predictive back gesture (re-test after switching to `OpenContainer` transitions).
- [ ] Add in-app rating prompt, app share flow, and GitHub repository links.
- [ ] Enhance Developer Profile page (`lib/pages/settings/developer_profile_page.dart`) with text animations.
- [ ] Consider adding a "Buy Me a Coffee" support page.

---

## Legal & Author

- **Privacy Policy:** [`docs/privacy-policy.md`](docs/privacy-policy.md)
- **Terms & Conditions:** [`docs/terms-and-conditions.txt`](docs/terms-and-conditions.txt)
- **Author:** Ammar Ismail
