# Phase 1 Guide: Core Location, Caching, Notification & Lifecycle Architecture

This guide documents all changes made in **Phase 1** and explains the end-to-end runtime flow across every scenario.

---

## 1. Summary of Phase 1 Changes

### New Typed Models
- [`UserLocation` & `LocationSource`](file:///C:/flutter_projects/project_azkar/lib/data/models/user_location.dart): Replaces untyped maps (`Map<String, dynamic>`) and Arabic source strings. Stores `latitude`, `longitude`, `city`, `country`, optional `countryCode` (ISO-2), and `source` (`gps`, `cachedGps`, `manual`). Removes the hardcoded Riyadh default fallback so notifications are never scheduled for a fake city.
- [`ScheduleFingerprint`](file:///C:/flutter_projects/project_azkar/lib/data/models/schedule_fingerprint.dart): Single JSON metadata record (`lastScheduledDate`, `latitude`, `longitude`, `effectiveMethodName`, `timezone`, `prayersEnabled`, `azkarEnabled`) replacing scattered cache keys. Compares UTC-normalized calendar dates so 23h/25h DST transitions never skew `daysLeft`.

### Hardened Core Services
- [`CacheService`](file:///C:/flutter_projects/project_azkar/lib/services/cache_service.dart):
  - Adds typed `cacheUserLocation` / `getUserLocation` (backwards-compatible with v1.0.1 cached keys).
  - Adds `cacheCalculationMethod` / `getCalculationMethod` (`null` = Auto).
  - Adds `cacheScheduleFingerprint` / `getScheduleFingerprint` / `clearScheduleFingerprint`.
  - Adds `CacheService.initForTesting(...)` for pure unit tests.
- [`LocationService`](file:///C:/flutter_projects/project_azkar/lib/services/location_service.dart): Wraps fallback `getLastKnownPosition()` safely in `try/catch` and exposes settings helpers.
- [`NotificationService`](file:///C:/flutter_projects/project_azkar/lib/services/notification_service.dart):
  - Adds `refreshLocalTimezone()` with `try/catch` fallback to `UTC` (prevents startup crashes on non-IANA OEM timezone strings and keeps timezone accurate across travel/DST).
  - Adds concurrency guard `_isRequestingPermissions` on `requestPermissions()` to prevent `PlatformException(permissionRequestInProgress)`.
  - Adds `inexactAllowWhileIdle` fallback in `scheduleZoned()` if `exact_alarms_not_permitted` is thrown.
- [`NotificationScheduler`](file:///C:/flutter_projects/project_azkar/lib/services/notification_scheduler.dart):
  - Unified serialized `sync(...)` entry point guarded by `_operationQueue`.
  - Uses calendar-day construction `DateTime(now.year, now.month, now.day + i)` (fixes DST day-shift/duplicate bug).
  - Enforces the 7-day / `<= 56` notification cap (`<= 42` prayers + `<= 14` morning/night azkar).
  - Disabling one toggle no longer wipes metadata or leaves stale alarms for the other toggle.

### Cubits, Lifecycle & UI Polish
- [`PrayerTimesCubit`](file:///C:/flutter_projects/project_azkar/lib/pages/home/cubits/prayer_times_cubit.dart) & [`PrayerTimesState`](file:///C:/flutter_projects/project_azkar/lib/pages/home/cubits/prayer_times_state.dart):
  - Loads cached location immediately on startup (normal card with prayers shown; small spinner only replaces the location icon while refreshing GPS).
  - Only shows the empty placeholder inside [`SummaryCard`](file:///C:/flutter_projects/project_azkar/lib/pages/home/widgets/summary_card.dart) when `location == null` (first launch before any location has ever been obtained).
  - Saves `Placemark.isoCountryCode` for Phase 3 calculation method accuracy.
  - Pull-to-refresh (`refreshLocation()`) no longer emits `LocationStatus.initial` (no flicker/duplicate dialogs) and keeps `force: true` with a ~900ms minimum indicator duration running concurrently with GPS.
  - Adds `_fetchToken` + `onAppResumed()` to recover cleanly if the app is backgrounded mid-fetch (>5s stale spinner recovery), refresh prayers/Hijri date overnight, and auto-recover when returning from System Settings.
  - Guards `allPrayers[activeListIndex]` bounds safely.
- [`SettingsCubit`](file:///C:/flutter_projects/project_azkar/lib/pages/settings/cubits/settings_cubit.dart): Loads persisted `CalculationMethod?`, blocks notification scheduling when `location == null`, and routes all toggle/method updates through `NotificationScheduler.sync(...)`.
- [`HomePage`](file:///C:/flutter_projects/project_azkar/lib/pages/home/view.dart), [`Body`](file:///C:/flutter_projects/project_azkar/lib/pages/home/body.dart), [`OfflineBanner`](file:///C:/flutter_projects/project_azkar/lib/pages/home/widgets/offline_banner.dart), [`TimeRemainingContainer`](file:///C:/flutter_projects/project_azkar/lib/pages/home/widgets/time_remaining_container.dart), [`SettingsPage`](file:///C:/flutter_projects/project_azkar/lib/pages/settings/settings_view.dart), [`AppDialog`](file:///C:/flutter_projects/project_azkar/lib/widgets/app_dialog.dart), [`PermissionDialog`](file:///C:/flutter_projects/project_azkar/lib/pages/home/widgets/permission_dialog.dart), and [`darkTheme`](file:///C:/flutter_projects/project_azkar/lib/utils/dark_theme.dart):
  - Unified dark-green dialog theme via `AppDialog` & `DialogThemeData`.
  - `OfflineBanner` now covers `LocationStatus.error` and only shows when falling back to a cached GPS location (fixed `"الموقع المحفوظ"` grammar).
  - `TimeRemainingContainer` defers `onTimerComplete` via `addPostFrameCallback` to prevent `setState during build`.

---

## 2. App Flowcharts (Every Scenario)

### Scenario A: App Startup & Location Resolution

```mermaid
flowchart TD
    A["App Launch (main.dart)"] --> B["CacheService.init() + NotificationService.init() (safe TZ -> UTC fallback)"]
    B --> C["PrayerTimesCubit.initialize()"]
    B --> D["SettingsCubit._init() (load toggles + calcMethod + check OS perms)"]

    C --> E{"Cached UserLocation exists?"}
    E -- "Yes" --> F["Calculate prayers & emit cached location immediately"]
    F --> G{"source == manual?"}
    G -- "Yes" --> H["Emit LocationStatus.success (Done - skip GPS)"]
    G -- "No (cachedGps)" --> I["Start _fetchGpsLocation (small spinner beside city)"]

    E -- "No (first launch)" --> J["SummaryCard shows 'جاري تحديد الموقع...' placeholder"]
    J --> I

    I --> K{"Location Service ON?"}
    K -- "No" --> L["Emit serviceDisabled -> PermissionDialog / Empty card or OfflineBanner"]
    K -- "Yes" --> M{"Permission granted?"}
    M -- "Denied" --> N["Emit permissionDenied -> PermissionDialog / Empty card or OfflineBanner"]
    M -- "Denied Forever" --> O["Emit permissionPermanentlyDenied -> PermissionDialog (App Settings)"]
    M -- "Granted" --> P["Get Position (10s/12s timeout -> safe getLastKnownPosition)"]

    P -- "Null" --> Q["Emit LocationStatus.error -> Empty card or OfflineBanner"]
    P -- "Position OK" --> R["Reverse Geocode (6s timeout)"]
    R -- "Placemark OK" --> S["Save city, country, isoCountryCode as gps -> Emit success & prayers"]
    R -- "Offline & <30km of cache" --> T["Preserve cached city/country/code, update coords -> Emit success"]
    R -- "Offline & no near cache" --> U["Use live coords ('موقعك الحالي'), do NOT poison cache -> Emit success"]
```

### Scenario B: Pull-to-Refresh & Background / Resume Recovery

```mermaid
flowchart TD
    A["User pulls to refresh OR App returns to foreground (onAppResumed)"] --> B{"Which trigger?"}

    B -- "Pull-to-Refresh" --> C["Start GPS + 900ms min UX timer concurrently (no initial flicker)"]
    C --> D{"GPS settles?"}
    D -- "Success" --> E["Emit success + prayers + force NotificationScheduler.sync()"]
    D -- "Fail" --> F["Keep cached location (if any) + show OfflineBanner / Empty action"]

    B -- "App Resumed" --> G["Recalculate prayers & Hijri date if location != null"]
    G --> H{"In-flight fetch stalled >= 5s?"}
    H -- "Yes" --> I["Increment _fetchToken (invalidates late old response) & reset _isFetching"]
    I --> J{"source == manual?"}
    J -- "Yes" --> K["Clear spinner -> emit success"]
    J -- "No" --> L["Trigger fresh _fetchGpsLocation"]

    H -- "No" --> M{"Previous status was serviceDisabled / denied?"}
    M -- "Yes & OS settings now allow" --> L
    M -- "No" --> N["Done"]
```

### Scenario C: Notification Sync & `ScheduleFingerprint`

```mermaid
flowchart TD
    A["NotificationScheduler.sync(...) queued in _operationQueue"] --> B{"location == null OR (!enablePrayers && !enableAzkar)?"}
    B -- "Yes" --> C["Cancel 1000..1045 & 2000..2014 -> Clear ScheduleFingerprint"]
    B -- "No" --> D["Refresh local TZ & compute effectiveMethod"]
    D --> E{"!force AND existing ScheduleFingerprint valid?\n(distance < 20km, same method, same TZ,\nsame toggles, 3..7 UTC calendar days left)"}
    E -- "Yes" --> F["No-op (Skip OS alarm churn)"]
    E -- "No" --> G["Cancel 1000..1045 & 2000..2014"]
    G --> H["Loop i = 0..6 calendar days: DateTime(year, month, day + i)"]
    H --> I["Schedule only future times (exactAllowWhileIdle -> inexact fallback on error)"]
    I --> J["Save new ScheduleFingerprint (lastDay = today + 6)"]
```

### Scenario D: Prayer Time Calculation & Timer Rollover

```mermaid
flowchart TD
    A["calculatePrayers()"] --> B{"location == null?"}
    B -- "Yes" --> C["Keep prayers empty & timerTarget = null"]
    B -- "No" --> D["Compute todayPrayers for (lat, lng, country, now, method)"]
    D --> E{"currentPrayer != none/sunrise AND < 25m elapsed?"}
    E -- "Yes" --> F["isPostAdhan = true, timerTarget = currentPrayerTime ('منذ الأذان')"]
    E -- "No" --> G{"nextPrayer == Prayer.none (after Isha)?"}
    G -- "Yes" --> H["Fetch tomorrow Fajr -> timerTarget = tomorrow.fajr, all isPassed = false"]
    G -- "No" --> I["timerTarget = timeForPrayer(nextPrayer), mark prior prayers isPassed = true"]
    F --> J["TimeRemainingContainer ticks 1s -> on finish, defers callback via addPostFrameCallback -> calculatePrayers()"]
    H --> J
    I --> J
```

---

## 3. Automated Test Coverage

Run `flutter test` and `flutter analyze` to verify:
- [notification_scheduler_test.dart](file:///C:/flutter_projects/project_azkar/test/services/notification_scheduler_test.dart)
- [prayer_times_cubit_test.dart](file:///C:/flutter_projects/project_azkar/test/cubits/prayer_times_cubit_test.dart)
- [settings_cubit_test.dart](file:///C:/flutter_projects/project_azkar/test/cubits/settings_cubit_test.dart)
