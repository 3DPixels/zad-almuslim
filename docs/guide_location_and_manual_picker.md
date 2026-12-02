# Location Resolution & Worldwide Manual Picker

**Key Files:**
- `lib/services/location_service.dart`
- `lib/data/models/user_location.dart`
- `lib/data/models/preset_location.dart`
- `lib/data/repos/preset_locations_repo.dart`
- `lib/extensions/string_extensions.dart`
- `lib/pages/home/cubits/prayer_times_cubit.dart`
- `lib/widgets/location_picker_sheet.dart`

---

## 1. `LocationService` (`lib/services/location_service.dart`)

- **What it does:** Wraps Android `Geolocator` and `Geocoding` platform calls with safe timeouts and `try/catch` guards so slow GPS locks or offline reverse geocoding never hang the app.
- **What it takes:**
  - `isServiceEnabled()`, `checkPermission()`, `requestPermission()` → no arguments.
  - `getLastKnownPosition()` / `getCurrentPosition()` → no arguments (uses `LocationAccuracy.medium`, 10s GPS limit / 12s Dart timeout, and 3s `getLastKnownPosition()` fallback).
  - `getPlacemark(double lat, double lng)` → geographic latitude and longitude (uses `locale: Locale('ar')` with a 6s timeout).
- **What it produces:**
  - `Future<bool>` / `Future<LocationPermission>` for OS service and permission checks.
  - `Future<Position?>` (falls back to cached OS position or `null` if unavailable).
  - `Future<Placemark?>` (Arabic address metadata, or `null` when offline/timed out).

```mermaid
flowchart TD
    A["LocationService.getCurrentPosition()"] --> B["Geolocator.getCurrentPosition (medium, 12s timeout)"]
    B -- "GPS position returned" --> C["Return Position"]
    B -- "Timeout or exception" --> D["getLastKnownPosition (3s timeout)"]
    D -- "Cached OS fix found" --> C
    D -- "Null or exception" --> E["Return null"]
```

---

## 2. `PresetLocationsRepo` & `ArabicNormalizationExtension` (`lib/data/repos/preset_locations_repo.dart`, `lib/extensions/string_extensions.dart`)

- **What it does:** Provides a built-in offline catalog of worldwide `PresetCountry` and `PresetCity` entries and performs bilingual search tolerant of Arabic diacritics, Alef variants (`أ إ آ ٱ`), `ة`/`ه`, `ى`/`ي`, casing, and ISO-2 codes.
- **What it takes:**
  - `PresetLocationsRepo.search(String rawQuery)` → raw search string from `LocationPickerSheet`.
  - `String.normalizeArabic()` → any Arabic or English string.
- **What it produces:**
  - `List<PresetLocationMatch>` (country + city pairs), ranking direct city matches ahead of country-wide matches, or `[]` when the normalized query is empty.
  - Normalized search key string from `normalizeArabic()`.

```mermaid
flowchart TD
    A["PresetLocationsRepo.search(rawQuery)"] --> B["query = rawQuery.normalizeArabic()"]
    B --> C{"query.isEmpty?"}
    C -- "Yes" --> D["Return empty list"]
    C -- "No" --> E["Loop each PresetCountry in countries"]
    E --> F["countryMatched = Ar/En contains query OR code.toLowerCase == query"]
    F --> G["Loop each PresetCity in country.cities"]
    G --> H{"city Ar/En contains query?"}
    H -- "Yes" --> I["Add to cityMatches"]
    H -- "No" --> J{"countryMatched == true?"}
    J -- "Yes" --> K["Add to countryOnlyMatches"]
    J -- "No" --> L["Skip city"]
    I --> M["Return [...cityMatches, ...countryOnlyMatches]"]
    K --> M
```

---

## 3. `PrayerTimesCubit` — Location Methods (`lib/pages/home/cubits/prayer_times_cubit.dart`)

- **What it does:** Manages startup cache hydration, live GPS acquisition, offline geocoding fallbacks, manual city persistence, switching back to GPS, pull-to-refresh, and recovering stalled GPS calls when returning from OS settings/background.
- **What it takes:**
  - Constructor: `(LocationService, AdhanService, {DateTime Function()? nowProvider})` (calls `initialize()` automatically unless disabled in tests).
  - `selectManualLocation({required PresetCountry country, required PresetCity city})` → chosen country & city models.
  - `initialize()`, `refreshLocation()`, `useGpsLocation()`, `onAppResumed()` → no arguments.
- **What it produces:**
  - Emits updated `PrayerTimesState` (`location`, `locationStatus`, `isManualRefresh`, `prayers`, countdown target).
  - Persists valid resolved/manual `UserLocation` (`latitude`, `longitude`, `city`, `country`, `countryCode`, `source`) to `CacheService`.
  - `refreshLocation()` and `useGpsLocation()` also return `Future<LocationStatus>` so callers (`LocationPickerSheet` / `Body`) can show a SnackBar when GPS fails while keeping manual mode active.

### Flowchart A: Startup & GPS Pipeline (`initialize` → `_fetchGpsLocation`)

```mermaid
flowchart TD
    A["initialize()"] --> B["Read CacheService.getUserLocation()"]
    B -- "Cached manual" --> C["Emit location + prayers (LocationStatus.success)"]
    C --> D["Stop (stay in manual mode, skip GPS)"]

    B -- "Cached GPS" --> E["Emit cached location + prayers (LocationStatus.initial)"]
    E --> F["_fetchGpsLocation()"]

    B -- "Null (first launch)" --> F
    F --> G["Emit LocationStatus.loading"]
    G --> H{"Location service ON?"}
    H -- "No" --> I["emitFailure(serviceDisabled)"]
    H -- "Yes" --> J{"Permission granted (or granted on request)?"}
    J -- "Denied" --> K["emitFailure(permissionDenied)"]
    J -- "Denied forever" --> L["emitFailure(permissionPermanentlyDenied)"]
    J -- "Granted" --> M["LocationService.getCurrentPosition()"]
    M -- "Null" --> N["emitFailure(error)"]
    M -- "Position OK" --> O["getPlacemark(lat, lng)"]
    O --> P{"Online placemark != null?"}
    P -- "Yes" --> Q["Clean city/country + ISO code -> Cache as LocationSource.gps"]
    P -- "No (offline)" --> R{"Distance to cache < 30 km?"}
    R -- "Yes" --> S["Keep cached city/country/code, update lat/lng -> Cache as gps"]
    R -- "No" --> T["Return 'موقعك الحالي' / 'غير معروف' without overwriting cache"]
    Q --> U["Calculate prayers & emit success"]
    S --> U
    T --> U
```

### Flowchart B: Manual Selection, Switching Back to GPS & Resume Recovery

```mermaid
flowchart TD
    A["User action"] --> B{"Which action?"}

    B -- "Pick city in LocationPickerSheet" --> C["selectManualLocation(country, city)"]
    C --> D["_fetchToken++ & _isFetching = false (cancel any in-flight GPS)"]
    D --> E["Cache UserLocation(source: manual) -> Emit success + prayers"]

    B -- "Tap 'Use GPS' or Pull-to-Refresh" --> F["_fetchGpsLocation(preserveManualOnFailure: source == manual)"]
    F -- "GPS OK" --> G["Cache UserLocation(source: gps) -> Emit success"]
    F -- "GPS failed & was manual" --> H["Keep manual location & LocationStatus.success -> Return failure status for SnackBar"]
    F -- "GPS failed & was NOT manual" --> I["Emit failure status (OfflineBanner or empty state)"]

    B -- "App returns to foreground" --> J["onAppResumed()"]
    J --> K["If location != null -> calculatePrayers()"]
    K --> L{"_isFetching AND elapsed >= 5s?"}
    L -- "Yes" --> M["_fetchToken++ & _isFetching = false -> Emit manual success or restart GPS"]
    L -- "No" --> N{"Recoverable error AND OS GPS/permission now enabled?"}
    N -- "Yes" --> O["Silent _fetchGpsLocation()"]
    N -- "No" --> P["Done"]
```

---

## 4. `LocationPickerSheet` (`lib/widgets/location_picker_sheet.dart`)

- **What it does:** Renders the modal bottom sheet allowing users to search cities/countries (`PresetLocationsRepo.search`), browse expandable country accordions, choose a manual city, or switch back to live GPS.
- **What it takes:** `BuildContext` via `LocationPickerSheet.show(context)` (reads `PrayerTimesCubit` from the widget tree).
- **What it produces:** Calls `PrayerTimesCubit.selectManualLocation(...)` or `PrayerTimesCubit.useGpsLocation()`, closes the sheet, and displays a floating SnackBar if switching back to GPS fails while in manual mode.
