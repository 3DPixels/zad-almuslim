# Guide: Location Resolution, Worldwide Manual Picker & Background Recovery

This guide explains how location acquisition, caching, manual worldwide city selection, GPS switching, and lifecycle recovery work across the app.

**Key Files:**
- `lib/data/models/user_location.dart`
- `lib/data/models/preset_location.dart`
- `lib/data/repos/preset_locations_repo.dart`
- `lib/extensions/string_extensions.dart`
- `lib/services/location_service.dart`
- `lib/pages/home/cubits/prayer_times_cubit.dart`
- `lib/pages/home/cubits/prayer_times_state.dart`
- `lib/widgets/location_picker_sheet.dart`
- `lib/pages/home/widgets/summary_card.dart`
- `lib/pages/home/widgets/offline_banner.dart`
- `lib/pages/home/widgets/permission_dialog.dart`
- `lib/pages/home/body.dart`
- `lib/pages/home/view.dart`

---

## 1. Before vs. After (What Changed & Why)

| Area | Old Behavior & Root Cause of Bugs | New Behavior & Improvement |
|---|---|---|
| **Default Riyadh fallback** | When no cached location existed and GPS failed/was denied, `PrayerTimesCubit` emitted Riyadh (`24.7136, 46.6753`), and `HomePage`'s `BlocListener` treated `serviceDisabled` / `permissionDenied` / `error` as "resolved" → **users outside Saudi Arabia could silently receive Riyadh prayer notifications.** | `PrayerTimesState.location` is `UserLocation?` (`null` until real GPS or manual selection). Notifications are strictly blocked when `location == null`. First-launch `SummaryCard` shows a clean placeholder with GPS retry + manual picker buttons. |
| **Untyped cache & Arabic source flags** | Cache returned `Map<String, dynamic>?`, `PrayerTimesState` stored loose strings (`locationSource = 'من الذاكرة المؤقتة'`), and `isoCountryCode` was discarded. | Replaced with immutable `UserLocation` + `LocationSource { gps, cachedGps, manual }` including `countryCode` (ISO 3166-1 alpha-2). |
| **Manual worldwide location** | No way to use the app if GPS was broken, denied, or disabled. | Added `PresetLocationsRepo` (85+ countries across all continents) + `LocationPickerSheet` with `normalizeArabic()` bilingual search. Manual selections persist as `LocationSource.manual` and skip GPS on future launches. |
| **Distinct UI & banner state** | `OfflineBanner` didn't handle `LocationStatus.error` (GPS timeout) and had `"الموقع محفوظة"` grammar typo. No non-GPS indicator existed. | `OfflineBanner` handles `error` too, fixes `"الموقع المحفوظ"`, stays hidden in `manual` mode, and `SummaryCard` shows `Icons.edit_location_alt_outlined` for manual vs. `Icons.location_on` for GPS vs. orange `Icons.location_off_outlined` for cached GPS fallback. |
| **Pull-to-refresh flicker** | `refreshLocation()` waited `1500ms` *before* starting GPS and re-read cache emitting `LocationStatus.initial`, causing UI flicker and re-triggering `PermissionDialog` / `scheduleNotifications`. | Runs `getCurrentPosition()` and a `900ms` UX floor concurrently (`Future.wait`), transitions straight to `loading` without emitting `initial`, and preserves manual selection if GPS fails during a manual-mode pull-to-refresh (showing a SnackBar instead). |
| **Mid-fetch background spinner trap** | `getLastKnownPosition()` wasn't wrapped in `try/catch`, and minimizing the app mid-fetch could freeze Android's location callback—leaving the loading spinner stuck forever on return. | Wrapped `getLastKnownPosition()` in `try/catch`; added `_fetchToken` + `_fetchStartedAt` + `WidgetsBindingObserver` (`HomePage` → `onAppResumed()`). If a fetch is stalled `>= 5s` on resume, `_fetchToken++` invalidates the late callback and restarts cleanly; also auto-recovers if the user enabled GPS in OS Settings. |
| **Startup card UX** | Keeping cached prayers visible was desired, never hiding them behind a full-card spinner on refresh. | Whenever `location != null` (cached or manual), `SummaryCard` always shows the full prayer card and swaps **only** the small pin icon beside the city for a spinner during GPS refresh. |

---

## 2. How the Feature Works

1. **Cold Start (`PrayerTimesCubit.initialize`):**
   - Reads `CacheService.getUserLocation()`.
   - If `cached != null`, calculates today's prayers immediately and emits location + prayers in one frame (`_buildStateWithPrayers`).
   - If `cached.source == LocationSource.manual`, stops right there (Option A: no GPS prompt, no `OfflineBanner`, `Icons.edit_location_alt_outlined` icon).
   - Otherwise (`cachedGps` or `null`), runs `_fetchGpsLocation(isManualRefresh: false)`.
2. **GPS Resolution (`_fetchGpsLocation` & `_resolveAndCacheLocation`):**
   - Checks `isServiceEnabled()` → `checkPermission()` / `requestPermission()` → `getCurrentPosition()` (10s/12s timeout → safe 3s `getLastKnownPosition()`) → `getPlacemark()` (6s timeout).
   - **Online placemark OK:** Cleans Arabic city (`locality` or `administrativeArea`), saves `country` + uppercase `isoCountryCode`, caches as `LocationSource.gps`.
   - **Offline (`place == null`), `< 30 km` from cache:** Keeps cached `city`, `country`, `countryCode`, updates coordinates in cache (keeps metro-area names intact).
   - **Offline, no nearby cache:** Uses live coordinates with `'موقعك الحالي'` / `'غير معروف'` without overwriting good disk cache.
3. **Manual Selection (`selectManualLocation`):**
   - Increments `_fetchToken++` and clears `_isFetching` so any slow in-flight GPS call cannot overwrite the user's pick.
   - Saves `UserLocation(..., source: LocationSource.manual)` with the country's ISO-2 `code` and emits `LocationStatus.success` + recalculated prayers atomically.
4. **Switching Back to GPS (`useGpsLocation` / `refreshLocation`):**
   - Tries live GPS with `preserveManualOnFailure: state.location?.source == LocationSource.manual`.
   - On success, overwrites cache with `LocationSource.gps` and switches icon to `Icons.location_on`.
   - On failure while in manual mode, emits `LocationStatus.success` (keeping manual city, manual icon, and no `OfflineBanner`), while returning the failure `LocationStatus` so `LocationPickerSheet` or `Body` shows a floating SnackBar.

---

## 3. Flowcharts

### Scenario A: Cold Start & Location Resolution

```mermaid
flowchart TD
    A["App Launch -> PrayerTimesCubit.initialize()"] --> B{"Cached UserLocation in CacheService?"}
    B -- "Yes: source == manual" --> C["Emit manual location + prayers + LocationStatus.success"]
    C --> D["Show edit_location_alt_outlined icon; skip GPS & OfflineBanner"]

    B -- "Yes: source == cachedGps" --> E["Emit cached city + prayers immediately"]
    E --> F["Start _fetchGpsLocation (small spinner replaces pin icon)"]

    B -- "No (First Launch)" --> G["SummaryCard shows 'جاري تحديد الموقع...' placeholder"]
    G --> F

    F --> H{"Service ON & Permission Granted?"}
    H -- "No" --> I["Emit serviceDisabled / permissionDenied / permissionPermanentlyDenied"]
    I --> J{"location != null?"}
    J -- "Yes (cachedGps)" --> K["Show OfflineBanner + orange icon + PermissionDialog"]
    J -- "No (null)" --> L["Empty SummaryCard shows GPS Retry + 'اختيار المدينة يدوياً'"]

    H -- "Yes" --> M["getCurrentPosition() (10s/12s -> safe getLastKnownPosition)"]
    M -- "Null" --> I
    M -- "Position OK" --> N["getPlacemark(lat, lng) (6s timeout)"]
    N -- "Placemark OK" --> O["Save city, country, isoCountryCode as gps -> Emit success"]
    N -- "Offline & < 30km" --> P["Preserve cached names/code, update coords -> Emit success"]
    N -- "Offline & >= 30km / no cache" --> Q["Use live coords without overwriting cache -> Emit success"]
```

### Scenario B: Manual Selection & Switching Back to GPS

```mermaid
flowchart TD
    A["User opens LocationPickerSheet\n(Card / OfflineBanner / PermissionDialog / Settings)"] --> B{"User action?"}
    B -- "Search or expand country -> Pick City" --> C["selectManualLocation(country, city)"]
    C --> D["Increment _fetchToken (cancel in-flight GPS)"]
    D --> E["Cache UserLocation(source: manual, countryCode) -> Emit success"]

    B -- "Tap 'استخدام الموقع الحالي (GPS)' OR Pull-to-Refresh" --> F["_fetchGpsLocation(preserveManualOnFailure: wasManual)"]
    F --> G{"GPS succeeded?"}
    G -- "Yes" --> O["Cache UserLocation(source: gps) -> Emit success (location_on icon)"]
    G -- "No & wasManual == true" --> H["Keep manual city & LocationStatus.success (no banner/dialog)"]
    H --> I["Show floating SnackBar with failure reason + Settings link"]
    G -- "No & wasManual == false" --> J["Emit failure status -> OfflineBanner or Empty State"]
```

### Scenario C: Background Stall & OS Settings Recovery (`onAppResumed`)

```mermaid
flowchart TD
    A["HomePage WidgetsBindingObserver -> AppLifecycleState.resumed"] --> B["PrayerTimesCubit.onAppResumed()"]
    B --> C["If location != null -> calculatePrayers() (refresh day/prayers)"]
    C --> D{"_isFetching AND elapsed >= 5s?"}
    D -- "Yes (OS stalled fetch)" --> E["_fetchToken++ (invalidate old coroutine), _isFetching = false"]
    E --> F{"source == manual?"}
    F -- "Yes" --> G["Emit success (clear spinner)"]
    F -- "No" --> H["Start fresh _fetchGpsLocation"]

    D -- "No" --> I{"Recoverable error AND OS Settings now allow GPS?"}
    I -- "Yes" --> H
    I -- "No" --> J["Done (old healthy fetch finishes if < 5s)"]
```

---

## 4. Interaction With Other Features

- **Notifications (`docs/guide_notifications_and_scheduler.md`):** `HomePage`'s `BlocListener` only calls `SettingsCubit.scheduleNotifications(...)` once `location != null` and status is resolved (`!= initial && != loading`). Switching between GPS and manual cities with different coordinates or `countryCode` automatically triggers `NotificationScheduler.sync(...)`.
- **Calculation Method (`docs/guide_prayer_calculation_and_methods.md`):** Both GPS (`Placemark.isoCountryCode`) and manual (`PresetCountry.code`) populate `UserLocation.countryCode`, which `AdhanService.getAutoMethodForCountry` uses for accurate regional calculation.
- **Settings UI (`lib/pages/settings/settings_view.dart`):** Displays the active location and mode (`GPS` vs. `يدوي`), opens `LocationPickerSheet`, and offers manual selection in `_showLocationRequiredDialog` when toggling notifications on without a location.
