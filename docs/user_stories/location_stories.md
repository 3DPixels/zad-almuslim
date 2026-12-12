# Location User Stories (`US-LOC`)

Covers `PrayerTimesCubit`, `LocationService`, `HomePage`, `SummaryCard`, `OfflineBanner`, `PermissionDialog`, and `LocationPickerSheet`.

---

## US-LOC-01: First Launch — Choose GPS & Grant Permission
- **Preconditions:** Fresh install (`CacheService.getUserLocation() == null`, `getLocationPromptSeen() == false`), OS location service ON, OS location permission `denied`.
- **Flow:**
  1. `PrayerTimesCubit.initialize()` checks `checkPermission()` without prompting OS, sees `denied`, and emits `LocationStatus.awaitingSetup` (`location: null`).
  2. `HomePage` shows the one-time welcome dialog (`'تحديد موقعك لمواقيت الصلاة'`) and caches `location_prompt_seen = true`.
  3. User taps **`تحديد عبر GPS`** (`useGpsLocation()`).
  4. `_fetchGpsLocation()` emits `loading`, calls `requestPermission()`, user taps Allow (`whileInUse`), GPS position & Arabic `Placemark` succeed.
- **Expected Result:**
  - `CacheService.cacheUserLocation(...)` persists coordinates, normalized city/country, uppercase `countryCode`, and `source: gps`.
  - `SummaryCard` switches to `_ResolvedSummaryContent` showing city, country, green pin icon, Hijri date, 6 prayer times, and live countdown.
  - `HomePage`'s `BlocListener<PrayerTimesCubit>` triggers `SettingsCubit.scheduleNotifications(location)` (does nothing if toggles are OFF).

## US-LOC-02: First Launch — Choose GPS While OS Location Service is Disabled (with Resume Recovery)
- **Preconditions:** Fresh install, OS Location Service OFF, OS location permission `denied`.
- **Flow:**
  1. User taps **`تحديد عبر GPS`** in the welcome dialog.
  2. `_fetchGpsLocation()` checks `isServiceEnabled()` -> `false` -> emits `LocationStatus.serviceDisabled` *before* requesting permission.
  3. `HomePage` shows `PermissionDialog` (`'خدمة الموقع معطلة'`). User taps **`تفعيل الموقع`** -> Android Location Settings opens.
  4. User turns Location Service ON and navigates back (`AppLifecycleState.resumed`).
  5. `PrayerTimesCubit.onAppResumed()` detects `state.locationStatus == LocationStatus.serviceDisabled && enabled == true` (even though permission is still `denied`) and calls `_fetchGpsLocation(isManualRefresh: false)`.
- **Expected Result:**
  - App immediately asks for location permission, fetches GPS, and updates `SummaryCard` automatically—never staying stuck on `serviceDisabled`.
  - Before returning (while still at `serviceDisabled`), `SummaryCard` subtitle informs the user they can also pull down to refresh.

## US-LOC-03: First Launch — Deny Location Permission (Once vs Permanently)
- **Preconditions:** Fresh install, OS Location Service ON.
- **Flow:**
  1. User taps **`تحديد عبر GPS`** and taps Deny on the OS permission prompt (`LocationPermission.denied` or `deniedForever`).
  2. `HomePage` shows `PermissionDialog` (`'صلاحية مطلوبة'` or `'صلاحية مرفوضة نهائياً'` with `'اختيار يدوياً'` and `'الإعدادات'` when permanent).
- **Expected Result:**
  - `SummaryCard` shows `_EmptyLocationContent` with `'لم يتم تحديد الموقع'`, pull-to-refresh hint, retry/settings button, and **`اختيار المدينة يدوياً`**.
  - If the user grants permission in Android App Settings and returns (`onAppResumed()`), `PrayerTimesCubit` automatically fetches GPS.

## US-LOC-04: First Launch — Dismiss Welcome Dialog ("لاحقاً")
- **Preconditions:** Fresh install, `getLocationPromptSeen() == false`.
- **Flow:**
  1. User taps **`لاحقاً`** on the welcome dialog.
  2. `HomePage` keeps `LocationStatus.awaitingSetup`.
- **Expected Result:**
  - `SummaryCard` shows `'حدد موقعك لعرض المواقيت'` with **`تحديد عبر GPS`** and **`اختيار المدينة يدوياً`** buttons.
  - Returning to the app (`onAppResumed()`) does **not** pop up an unrequested OS permission dialog while in `awaitingSetup` unless permission was granted externally.
  - Reopening the app later does **not** re-show the welcome dialog (`location_prompt_seen == true`).

## US-LOC-05: Manual City Selection (Welcome Dialog, Empty Card, or Settings)
- **Preconditions:** Any location state.
- **Flow:**
  1. User opens `LocationPickerSheet` (tapping `'اختيار يدوياً'`, Settings `'الموقع'`, or the city row on `SummaryCard`).
  2. User searches in Arabic or English (e.g., `'القاهرة'` / `'Cairo'`) or expands a country, and taps a city.
  3. `PrayerTimesCubit.selectManualLocation()` increments `_fetchToken` (cancelling any in-flight GPS call), persists `LocationSource.manual`, and calculates prayers immediately.
- **Expected Result:**
  - `SummaryCard` immediately updates with the selected city and edit-location icon.
  - On future cold starts, `PrayerTimesCubit.initialize()` loads the manual location immediately and skips GPS completely (`getCurrentPosition` is never called).

## US-LOC-06: Returning Launch — Cached GPS + Live Refresh
- **Preconditions:** Cached GPS record exists in `CacheService`.
- **Flow:**
  1. `PrayerTimesCubit.initialize()` emits cached location immediately with `LocationStatus.initial` (converted to `LocationSource.cachedGps`) so prayer times appear instantly without waiting on GPS.
  2. Immediately starts `_fetchGpsLocation(isManualRefresh: false)` (`LocationStatus.loading` spinner next to city name and in Settings `'الموقع'` tile).
- **Expected Result:**
  - Live GPS updates coordinates, city, and `LocationSource.gps`, and triggers `SettingsCubit.scheduleNotifications()`.

## US-LOC-07: Returning Launch — Offline / GPS Failure with Cached GPS Fallback
- **Preconditions:** Cached GPS location exists; device is offline or GPS service/permission is disabled.
- **Flow:**
  1. `initialize()` loads cached GPS prayer times immediately.
  2. Live GPS fails (`serviceDisabled`, `permissionDenied`, `permissionPermanentlyDenied`, or `error`).
- **Expected Result:**
  - Prayer times remain visible using the cached location.
  - `Body` displays `OfflineBanner` warning that cached location is in use.
  - `SummaryCard` shows an orange off-pin icon next to the cached city.

## US-LOC-08: Live GPS Succeeds Offline (No Internet for Reverse Geocoding)
- **Preconditions:** GPS returns coordinates, `getPlacemark()` returns `null` (offline or HMS without GMS Geocoder).
- **Flow (`_resolveLocation`):**
  1. **Within 30 km of cached location:** Preserves cached city/country/countryCode with fresh GPS coordinates (`shouldCache: true`).
  2. **Far from cache, within 100 km of a preset city:** Matches nearest city from `PresetLocationsRepo.findNearestCity(...)` (`shouldCache: true`).
  3. **Remote location (> 100 km from any preset, no nearby cache):** Falls back to `'موقعك الحالي'` / `'غير معروف'` (`countryCode: null`, `Muslim World League`) and sets `shouldCache: false` so good disk cache is never overwritten.

## US-LOC-09: Pull-to-Refresh While Manual Location is Active
- **Preconditions:** `location.source == LocationSource.manual`.
- **Flow:** User pulls down on `HomePage` (`Body` `CupertinoSliverRefreshControl` -> `PrayerTimesCubit.refreshLocation()`).
- **Expected Result:**
  - **If GPS succeeds:** Switches to live GPS, caches it, and forces notification sync (`isManualRefresh: true`).
  - **If GPS fails:** `preserveManualOnFailure` keeps `LocationStatus.success` and the manual city intact, and `Body` displays an `AppSnackBar` (`'تعذر الوصول إلى GPS، تم الإبقاء على موقعك المحدد يدوياً'`).

## US-LOC-10: Switching Back to GPS from Settings `LocationPickerSheet`
- **Preconditions:** User is on `SettingsPage` and opens `LocationPickerSheet`, then taps `'استخدام الموقع الحالي تلقائياً (GPS)'`.
- **Expected Result:**
  - Sheet pops; `AppSettingsSection`'s `'الموقع'` subtitle displays an inline spinner + `'جاري تحديد الموقع...'` while `LocationStatus.loading` is active.
  - If previously manual and GPS fails, an `AppSnackBar` explains the manual city was preserved with an `'الإعدادات'` action when applicable.

## US-LOC-11: Stalled GPS Recovery & Race Prevention
- **Flow:**
  - **Stalled GPS (>= 5s):** If the OS froze an in-flight GPS call while backgrounded, `onAppResumed()` detects `_nowProvider().difference(_fetchStartedAt!) >= 5s`, increments `_fetchToken` to invalidate the stale request, and restarts cleanly.
  - **Manual Pick During In-Flight GPS:** `selectManualLocation()` increments `_fetchToken`, preventing a late GPS callback from overwriting the manual cache or state.

## US-LOC-12: Calculation Method & Hijri Offset Changes
- **Flow:** User changes Calculation Method (`CalculationMethodDialog`) or Hijri offset (`-2..+2` in `HijriOffsetDialog`).
- **Expected Result:**
  - `SettingsCubit` persists the choice and emits updated `SettingsState`.
  - `HomePage`'s `BlocListener<SettingsCubit>` immediately calls `PrayerTimesCubit.calculatePrayers()`.
  - When Umm al-Qura is active during Ramadan (respecting `hijriOffset`), `AdhanService` applies `+30` minutes to Isha.
  - If any notification toggle is ON, `SettingsCubit` force-reschedules all 7 days.
