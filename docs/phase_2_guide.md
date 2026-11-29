# Phase 2 Guide: Worldwide Manual Location Selection, Caching & GPS/Manual UX

This guide documents all changes implemented in **Phase 2**, explains the updated app flows, and visualizes every scenario with flowcharts.

---

## 1. Summary of Phase 2 Changes

### Extensions & Worldwide Offline Catalog
- `lib/extensions/string_extensions.dart`: Adds `normalizeArabic()` to strip diacritics/tatweel, unify Alef/Taa-Marbuta/Alef-Maksura forms (`أ إ آ ٱ → ا`, `ة → ه`, `ى → ي`), lowercase English letters, and collapse extra spaces.
- `lib/data/models/preset_location.dart`: Adds immutable `PresetCity`, `PresetCountry`, and `PresetLocationMatch` models carrying Arabic/English names, coordinates, and ISO 3166-1 alpha-2 country codes.
- `lib/data/repos/preset_locations_repo.dart`: Adds an offline worldwide dataset of 85+ countries across the Arab world, Asia, Europe, the Americas, Sub-Saharan Africa, and Oceania, plus `PresetLocationsRepo.search(query)` for bilingual/normalized search.

### Cubit & Mode-Switching Logic
- `lib/pages/home/cubits/prayer_times_cubit.dart`:
  - `selectManualLocation({required PresetCountry country, required PresetCity city})`: Cancels any in-flight GPS fetch (`_fetchToken++`), caches the city as `LocationSource.manual` (with ISO `countryCode`), updates state atomically to `LocationStatus.success`, and recalculates prayers immediately.
  - `_fetchGpsLocation(..., preserveManualOnFailure)`: Returns the actual `LocationStatus` outcome. When `preserveManualOnFailure` is `true` and GPS fails, the active manual city stays in `LocationStatus.success` (no error banner or permission dialog) while returning the failure reason so the UI can inform the user with a SnackBar.
  - `useGpsLocation()` & `refreshLocation()`: Both allow switching back to live GPS cleanly while safely preserving any manual selection if GPS fails.

### UI & UX Integration
- `lib/widgets/location_picker_sheet.dart`: Searchable dark-themed bottom sheet featuring:
  - A prominent top card **`"استخدام الموقع الحالي تلقائياً (GPS)"`** (with an active badge when in GPS mode).
  - Live bilingual/normalized search across all cities, countries, and ISO-2 codes.
  - An expandable worldwide country/city list highlighting the active manual selection.
- `lib/pages/home/widgets/summary_card.dart`:
  - Makes the location header tappable to open `LocationPickerSheet`.
  - Shows a distinct non-GPS icon (`Icons.edit_location_alt_outlined`) when `LocationSource.manual` is active (vs. `Icons.location_on` for GPS and `Icons.location_off_outlined` for cached error fallback).
  - Adds an **`"اختيار المدينة يدوياً"`** button inside the no-location empty state on first launch.
- `lib/pages/home/widgets/offline_banner.dart`: Remains hidden in manual mode and adds a compact **`"اختيار الموقع يدوياً"`** button when displaying a cached GPS fallback.
- `lib/pages/home/widgets/permission_dialog.dart`: Adds an **`"اختيار يدوياً"`** button so users who decline GPS or keep Location Services off can immediately pick a city.
- `lib/pages/home/body.dart`: Shows a floating SnackBar when pulling to refresh in manual mode if GPS is unavailable (`"تعذر الوصول إلى GPS، تم الإبقاء على موقعك المحدد يدوياً"`).
- `lib/pages/settings/settings_view.dart`:
  - Adds a **`"الموقع"`** row displaying the active city/country + mode (`GPS` or `يدوي`) and opening `LocationPickerSheet`.
  - Updates the notification location-required dialog to offer both **`"اختيار يدوياً"`** and **`"تحديد عبر GPS"`**.

---

## 2. Updated App Flows & Flowcharts

### Scenario A: Cold Start Flow (Manual Mode vs. Cached GPS vs. First Launch)

```mermaid
flowchart TD
    A["App Launch -> PrayerTimesCubit.initialize()"] --> B{"Saved location in CacheService?"}
    B -- "Yes: source == manual" --> C["Emit manual city + prayers + LocationStatus.success"]
    C --> D["Skip GPS & OfflineBanner; show manual icon (edit_location_alt_outlined)"]
    D --> E["HomePage listener syncs notifications via NotificationScheduler.sync()"]

    B -- "Yes: source == cachedGps" --> F["Emit cached city + prayers immediately"]
    F --> G["Run _fetchGpsLocation (small spinner beside city)"]
    G -- "GPS OK" --> H["Cache & emit gps + LocationStatus.success -> show GPS icon (location_on)"]
    G -- "GPS Fails" --> I["Keep cached city + show OfflineBanner (with Manual Picker CTA)"]

    B -- "No (First Launch)" --> J["SummaryCard shows 'جاري تحديد الموقع...'"]
    J --> G2["Run _fetchGpsLocation"]
    G2 -- "GPS OK" --> H
    G2 -- "GPS Fails" --> K["Keep location = null (notifications blocked) -> Show GPS Retry + Manual Picker buttons"]
```

### Scenario B: Selecting a Manual Location (From Card, Banner, Dialog, or Settings)

```mermaid
flowchart TD
    A["User opens LocationPickerSheet\n(from SummaryCard / OfflineBanner / PermissionDialog / Settings)"] --> B["Search Arabic/English or expand Country -> Tap City"]
    B --> C["PrayerTimesCubit.selectManualLocation(country, city)"]
    C --> D["Increment _fetchToken (ignore any late in-flight GPS response)"]
    D --> E["Save UserLocation(source: manual, countryCode) to CacheService"]
    E --> F["Emit LocationStatus.success + recalculated prayers"]
    F --> G["Hide OfflineBanner; show manual icon in SummaryCard"]
    F --> H["HomePage BlocListener detects location change -> sync notifications for manual city"]
```

### Scenario C: Switching Back to GPS (Picker Button or Pull-to-Refresh)

```mermaid
flowchart TD
    A["User taps 'استخدام الموقع الحالي (GPS)' OR Pulls to Refresh"] --> B["PrayerTimesCubit runs _fetchGpsLocation(preserveManualOnFailure: wasManual)"]
    B --> C{"GPS Service + Permission + Position OK?"}
    C -- "Yes" --> D["Reverse geocode -> Save UserLocation(source: gps) -> Emit success"]
    D --> E["Icon updates to GPS (location_on) & NotificationScheduler syncs"]

    C -- "No & wasManual == true" --> F["Keep manual location & LocationStatus.success (no OfflineBanner / no PermissionDialog)"]
    F --> G["Show floating SnackBar explaining GPS failed + optional Settings link"]

    C -- "No & wasManual == false" --> H["Emit failure status -> Show OfflineBanner (if cached) or Empty State (if null)"]
```

---

## 3. Automated Tests Added in Phase 2

- `test/extensions/string_extensions_test.dart`: Verifies Arabic diacritic/letter normalization and English case folding.
- `test/data/preset_locations_repo_test.dart`: Validates ISO-2 codes, coordinate bounds, worldwide coverage, and Arabic/English/ISO search.
- `test/cubits/prayer_times_cubit_test.dart`: Adds coverage for `selectManualLocation` (including cancelling in-flight GPS), skipping GPS on manual cold start, and `useGpsLocation()` switching vs. failure preservation.
