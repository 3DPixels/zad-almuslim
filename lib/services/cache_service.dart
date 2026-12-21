import 'dart:convert';

import 'package:adhan/adhan.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models/schedule_fingerprint.dart';
import '../data/models/user_location.dart';
import '../utils/enums.dart';
import 'key_value_store.dart';

sealed class CacheService {
  /// Active key-value backend shared across cache services (production prefs or test store).
  static late KeyValueStore _store;

  /// Shared key-value backend initialized by [init] or [initForTesting].
  static KeyValueStore get store => _store;

  static const _latKey = 'user_lat';
  static const _lngKey = 'user_lng';
  static const _cityKey = 'user_city';
  static const _countryKey = 'user_country';
  static const _countryCodeKey = 'user_country_code';
  static const _locationSourceKey = 'user_location_source';
  static const _calcMethodKey = 'calc_method';
  static const _hijriOffsetKey = 'hijri_offset';
  static const _prayerToggleKey = 'toggle_prayers';
  static const _solarToggleKey = 'toggle_solar';
  // LEGACY KEY: Keeps the existing SharedPreferences key name so upgrading users keep their saved behaviour.
  static const _notificationBehaviourKey = 'prayer_notification_sound';
  static const _adhanReciterKey = 'adhan_reciter';
  static const _scheduleMetaKey = 'schedule_meta';
  static const _locationPromptSeenKey = 'location_prompt_seen';

  /// Initializes [SharedPreferencesWithCache] and binds [SharedPrefsStore] to [_store].
  ///
  /// Called once from `main()` before `runApp()`.
  static Future<void> init() async {
    final prefsWithCache = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    );
    _store = SharedPrefsStore(prefsWithCache);
  }

  /// Initializes an isolated [InMemoryStore] backing [_store] for unit and widget tests.
  ///
  /// Called in `setUp()` of cubit/service tests.
  @visibleForTesting
  static void initForTesting([Map<String, Object>? initialValues]) {
    _store = InMemoryStore(initialValues);
  }

  // --- Location ---

  /// Persists the resolved GPS or manually selected [location] to disk.
  ///
  /// Called by [PrayerTimesCubit.selectManualLocation] when a city is picked manually and by
  /// [PrayerTimesCubit._fetchGpsLocation] when live GPS resolves (and `shouldCache` is true).
  static Future<void> cacheUserLocation(
    UserLocation location, // Resolved GPS or manually chosen location to save to disk.
  ) async {
    await _store.setDouble(_latKey, location.latitude);
    await _store.setDouble(_lngKey, location.longitude);
    await _store.setString(_cityKey, location.city);
    await _store.setString(_countryKey, location.country);
    await _store.setString(_locationSourceKey, location.source.name);

    // Store normalized uppercase ISO code if present, or clear any previous code if null.
    final code = location.countryCode?.trim();
    if (code != null && code.isNotEmpty) {
      await _store.setString(_countryCodeKey, code.toUpperCase());
    } else {
      await _store.remove(_countryCodeKey);
    }
  }

  /// Reads the persisted [UserLocation] from disk, or returns `null` if any mandatory field is missing.
  ///
  /// Any non-manual record is downgraded to [LocationSource.cachedGps] until live GPS resolves.
  /// Called by [PrayerTimesCubit.initialize], [PrayerTimesCubit._fetchGpsLocation], and [SettingsCubit._init].
  static UserLocation? getUserLocation() {
    final lat = _store.getDouble(_latKey);
    final lng = _store.getDouble(_lngKey);
    final city = _store.getString(_cityKey);
    final country = _store.getString(_countryKey);
    final rawSource = _store.getString(_locationSourceKey);

    // Return null if any mandatory field is missing.
    if (lat == null || lng == null || city == null || country == null || rawSource == null) {
      return null;
    }

    // Any non-manual location loaded from disk is tagged as cachedGps until live GPS resolves.
    final effectiveSource = rawSource == LocationSource.manual.name
        ? LocationSource.manual
        : LocationSource.cachedGps; // Effective startup source distinguishing manual vs cached GPS.

    // Assemble and return the typed UserLocation object.
    return UserLocation(
      latitude: lat,
      longitude: lng,
      city: city,
      country: country,
      countryCode: _store.getString(_countryCodeKey),
      source: effectiveSource,
    );
  }

  // --- Calculation Method ---

  /// Persists the user's chosen [method], or removes the key when `null` (Auto mode).
  ///
  /// Called by [SettingsCubit.updateCalculationMethod] when changed in `CalculationMethodDialog`.
  static Future<void> cacheCalculationMethod(CalculationMethod? method) async {
    // Remove stored key in Auto mode so future launches resolve dynamically by country.
    if (method == null) {
      await _store.remove(_calcMethodKey);
    } else {
      await _store.setString(_calcMethodKey, method.name);
    }
  }

  /// Reads the persisted [CalculationMethod] override, or `null` if Auto mode is active.
  ///
  /// Called by [SettingsCubit._init] and [PrayerTimesCubit._buildStateWithPrayers].
  static CalculationMethod? getCalculationMethod() {
    final saved = _store.getString(_calcMethodKey); // Stored CalculationMethod enum name.
    if (saved == null) return null;

    // Match against CalculationMethod enum values safely.
    for (final method in CalculationMethod.values) {
      if (method.name == saved) return method;
    }
    return null;
  }

  // --- Hijri Calendar Offset ---

  /// Persists the signed Hijri calendar day [offset] (`-2..+2`).
  ///
  /// Called by [SettingsCubit.updateHijriOffset] when changed in `HijriOffsetDialog`.
  static Future<void> cacheHijriOffset(int offset) async =>
      await _store.setInt(_hijriOffsetKey, offset);

  /// Reads the persisted Hijri calendar day offset, defaulting to `0`.
  ///
  /// Called by [SettingsCubit._init] and [PrayerTimesCubit._buildStateWithPrayers].
  static int getHijriOffset() => _store.getInt(_hijriOffsetKey) ?? 0;

  // --- Notifications Toggles ---

  /// Persists whether daily prayer notifications are enabled.
  ///
  /// Called by [SettingsCubit._init], [SettingsCubit._disableTogglesAndCancel], and
  /// [SettingsCubit._handleNotificationToggle].
  static Future<void> cachePrayerToggle(bool val) async =>
      await _store.setBool(_prayerToggleKey, val);

  /// Reads whether prayer notifications were enabled (`false` by default).
  ///
  /// Called by [SettingsCubit._init].
  static bool getPrayerToggle() => _store.getBool(_prayerToggleKey) ?? false;

  /// Persists whether morning/evening Azkar notifications are enabled.
  ///
  /// Called by [SettingsCubit._init], [SettingsCubit._disableTogglesAndCancel], and
  /// [SettingsCubit._handleNotificationToggle].
  static Future<void> cacheMorningNightAzkarToggle(bool val) async =>
      await _store.setBool(_solarToggleKey, val);

  /// Reads whether morning/evening Azkar notifications were enabled (`false` by default).
  ///
  /// Called by [SettingsCubit._init].
  static bool getMorningNightAzkarToggle() => _store.getBool(_solarToggleKey) ?? false;

  // --- Notification Behaviour ---

  /// Persists the selected [NotificationBehaviour] enum name.
  static Future<void> cacheNotificationBehaviour(NotificationBehaviour behaviour) async =>
      await _store.setString(_notificationBehaviourKey, behaviour.name);

  /// Reads the persisted [NotificationBehaviour], defaulting to [NotificationBehaviour.systemDefault].
  static NotificationBehaviour getNotificationBehaviour() {
    final saved = _store.getString(_notificationBehaviourKey);
    if (saved == null) return NotificationBehaviour.systemDefault;

    for (final behaviour in NotificationBehaviour.values) {
      if (behaviour.name == saved) return behaviour;
    }
    return NotificationBehaviour.systemDefault;
  }

  // --- Adhan Reciter ---

  /// Persists the selected [AdhanReciter] enum name.
  static Future<void> cacheAdhanReciter(AdhanReciter reciter) async =>
      await _store.setString(_adhanReciterKey, reciter.name);

  /// Reads the persisted [AdhanReciter], defaulting to [AdhanReciter.naserAlQattamy].
  static AdhanReciter getAdhanReciter() {
    final saved = _store.getString(_adhanReciterKey);
    if (saved == null) return AdhanReciter.naserAlQattamy;

    for (final reciter in AdhanReciter.values) {
      if (reciter.name == saved) return reciter;
    }
    return AdhanReciter.naserAlQattamy;
  }

  // --- Notification Scheduler Fingerprint ---

  /// Serializes and saves [fingerprint] to disk after a 7-day notification batch is scheduled.
  ///
  /// Called at the end of [NotificationScheduler.sync].
  static Future<void> cacheScheduleFingerprint(ScheduleFingerprint fingerprint) async {
    await _store.setString(_scheduleMetaKey, jsonEncode(fingerprint.toJson()));
  }

  /// Reads and validates the cached [ScheduleFingerprint], returning `null` if absent or malformed.
  ///
  /// Called by [NotificationScheduler.sync] to check whether OS alarms can be reused without re-scheduling.
  static ScheduleFingerprint? getScheduleFingerprint() {
    final raw = _store.getString(_scheduleMetaKey);
    if (raw == null) return null;

    // Decode and validate JSON safely so corrupted data never crashes scheduling.
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return ScheduleFingerprint.tryFromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  /// Removes the cached [ScheduleFingerprint].
  ///
  /// Called by [NotificationScheduler.cancelAll] and [NotificationScheduler.sync] when notifications
  /// are disabled or `location == null`.
  static Future<void> clearScheduleFingerprint() async {
    await _store.remove(_scheduleMetaKey);
  }

  // --- First-Launch Location Prompt ---

  /// Persists whether the first-launch welcome location dialog has been shown.
  ///
  /// Called by `HomePage._maybeShowWelcomeLocationDialog` when the welcome prompt opens.
  static Future<void> cacheLocationPromptSeen(bool val) async =>
      await _store.setBool(_locationPromptSeenKey, val);

  /// Reads whether the first-launch welcome location dialog was already shown (`false` by default).
  ///
  /// Called by `HomePage._maybeShowWelcomeLocationDialog` on initial build and status changes.
  static bool getLocationPromptSeen() => _store.getBool(_locationPromptSeenKey) ?? false;
}
