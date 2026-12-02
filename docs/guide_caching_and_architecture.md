# Guide: Caching Layer, Dialog System & Overall App Architecture

This guide explains the `CacheService` persistence architecture, unified dialog styling, automated unit test strategy, and how all services, cubits, and UI screens connect together from `lib/main.dart`.

**Key Files:**
- `lib/main.dart`
- `lib/services/cache_service.dart`
- `lib/services/azkar_cache_service.dart`
- `lib/utils/dark_theme.dart`
- `lib/widgets/app_dialog.dart`
- `lib/pages/home/view.dart`
- `lib/pages/settings/settings_view.dart`
- `test/` (7 test files, 39 tests)

---

## 1. Before vs. After (What Changed & Why)

| Area | Old Behavior & Limitations | New Behavior & Improvement |
|---|---|---|
| **Untestable static `CacheService`** | `CacheService` talked directly to `SharedPreferencesWithCache`, making pure Dart unit tests crash with `MissingPluginException`. Old code also carried scattered legacy schedule keys (`last_scheduled_date`, `sched_lat`, `sched_lng`) and untyped `Map<String, dynamic>` location data. | Introduced private `_KeyValueStore` (`_SharedPrefsStore` in production, `_InMemoryStore` via `@visibleForTesting initForTesting(...)` in tests). Replaced untyped maps and scattered schedule keys with typed `UserLocation` and JSON `ScheduleFingerprint`, and removed obsolete legacy code. |
| **Inconsistent dialogs across screens** | `PermissionDialog` and Settings' feedback dialog used raw `showAdaptiveDialog`, while `CalculationMethodDialog` used a hardcoded `Color(0xFF161F18)` and `Colors.green`, looking inconsistent across the app. | Added `DialogThemeData` to `lib/utils/dark_theme.dart` and created `lib/widgets/app_dialog.dart`. Unified `PermissionDialog`, Settings dialogs (`"الموقع مطلوب"`, `"اقتراحات وشكاوى"`), `CalculationMethodDialog`, and `HijriOffsetDialog` under one dark-green rounded design with icon badges. |
| **Dual-cubit coordination complexity** | Dialogs previously had to manually call both `SettingsCubit` and `PrayerTimesCubit` with override flags (`selectedMethod`, `useAutoMethod`) to avoid async cache races. | `SettingsCubit` persists settings first (`< 1ms` in `SharedPreferencesWithCache`) and emits immediately; `HomePage`'s `BlocListener<SettingsCubit, SettingsState>` triggers zero-arg `PrayerTimesCubit.calculatePrayers()`, keeping `CacheService` as the single source of truth. |
| **Unused import warning & zero tests** | `flutter analyze` flagged an unused import in `lib/pages/home/widgets/home_azkar_grid.dart`, and there were no unit tests covering location, scheduler, or cubits. | Fixed the analyzer warning (`No issues found!`) and built a 39-test unit suite under `test/`. |

---

## 2. Persistence Keys in `CacheService`

| Key | Type | Managed By | Purpose |
|---|---|---|---|
| `'user_lat'`, `'user_lng'`, `'user_city'`, `'user_country'` | `double` / `String` | `cacheUserLocation` / `getUserLocation` | Active coordinates and Arabic display names. |
| `'user_country_code'` | `String?` | `cacheUserLocation` / `getUserLocation` | ISO-2 country code (`EG`, `SA`, etc.) for `AdhanService`. |
| `'user_location_source'` | `String` | `cacheUserLocation` / `getUserLocation` | `LocationSource` (`gps`, `cachedGps`, `manual`). |
| `'calc_method'` | `String?` | `cacheCalculationMethod` / `getCalculationMethod` | Explicit `CalculationMethod.name`; absent = Auto. |
| `'hijri_offset'` | `int` | `cacheHijriOffset` / `getHijriOffset` | Signed Hijri day offset (`-2..+2`, default `0`). |
| `'toggle_prayers'` | `bool` | `cachePrayerToggle` / `getPrayerToggle` | Daily prayer + Shurooq notifications switch state. |
| `'toggle_solar'` | `bool` | `cacheMorningNightAzkarToggle` / `getMorningNightAzkarToggle` | Morning/evening Azkar reminders switch state. |
| `'schedule_meta'` | JSON `String` | `cacheScheduleFingerprint` / `getScheduleFingerprint` | Serialized `ScheduleFingerprint` for skip/invalidation checks. |

*(Note: `lib/services/azkar_cache_service.dart` continues sharing `CacheService.prefsWithCache` for daily Azkar progress and lifetime counts.)*

---

## 3. Master End-to-End Architecture Flowchart

```mermaid
flowchart TD
    Main["lib/main.dart\nCacheService.init() + NotificationService.init()"] --> PTC["PrayerTimesCubit.initialize()"]
    Main --> SC["SettingsCubit._init()"]

    PTC --> LS["LocationService\n(GPS + Geocoding)"]
    PTC --> CS["CacheService\n(_SharedPrefsStore / _InMemoryStore)"]
    PTC --> AS["AdhanService\n(ISO-2 + >=48deg HighLat + Ramadan +30m)"]

    SC --> CS
    SC --> NS["NotificationService\n(TZ refresh + Exact/Inexact fallback)"]
    SC --> Sched["NotificationScheduler\n(_operationQueue + ScheduleFingerprint)"]
    Sched --> AS
    Sched --> NS
    Sched --> CS

    PTC --> Home["HomePage (AutomaticKeepAlive + WidgetsBindingObserver)"]
    SC --> Home
    Home --> Summary["SummaryCard + TimeRemainingContainer"]
    Home --> Banner["OfflineBanner / PermissionDialog"]
    PTC --> Settings["SettingsPage"]
    SC --> Settings
    Settings --> Pickers["LocationPickerSheet / CalculationMethodDialog / HijriOffsetDialog"]
```

---

## 4. Automated Test Suite Overview (`39` Tests)

- `test/extensions/string_extensions_test.dart`: Arabic normalization & English case folding.
- `test/extensions/date_time_extensions_test.dart`: Hijri conversion offsets (`-2..+2`), Ramadan boundary checks, out-of-range safety.
- `test/data/preset_locations_repo_test.dart`: ISO-2 validity, lat/lng bounds, worldwide coverage, bilingual search.
- `test/services/adhan_service_test.dart`: ISO-2 country mapping, exhaustive `getMethodName`, `>= 48°` `HighLatitudeRule`, Umm al-Qura Ramadan `+30m` Isha & `hijriOffset` interaction.
- `test/services/notification_scheduler_test.dart`: 7-day cap (`<= 56`), day-0 past skipping, DST calendar-day safety, `ScheduleFingerprint` skip/invalidation (`distance`, `method`, `timezone`, `toggles`, `hijriOffset`, `daysLeft`), `location == null` cancel, FIFO `_operationQueue` serialization.
- `test/cubits/prayer_times_cubit_test.dart`: Cold start (fresh vs. cached GPS vs. manual), GPS failures keeping `location == null`, offline `< 30km` vs. `> 30km`, `refreshLocation` non-flicker, `onAppResumed` stall recovery (`>= 5s`) & Settings recovery, post-Adhan 25m window & after-Isha reset, manual selection cancelling in-flight GPS, `useGpsLocation` switching vs. failure preservation, zero-arg `calculatePrayers()`.
- `test/cubits/settings_cubit_test.dart`: Hydration, revoked OS permission reset, `location == null` toggle blocking, single-toggle preserve, `updateCalculationMethod` & `updateHijriOffset` persistence and rescheduling.
