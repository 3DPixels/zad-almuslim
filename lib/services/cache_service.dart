import 'dart:convert';

import 'package:adhan/adhan.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models/schedule_fingerprint.dart';
import '../data/models/user_location.dart';
import '../utils/enums.dart';

/// Abstraction over the underlying key-value storage so production uses
/// [SharedPreferencesWithCache] while unit tests can swap in an in-memory map.
sealed class _KeyValueStore {
  double? getDouble(String key);
  Future<void> setDouble(String key, double value);
  String? getString(String key);
  Future<void> setString(String key, String value);
  int? getInt(String key);
  Future<void> setInt(String key, int value);
  bool? getBool(String key);
  Future<void> setBool(String key, bool value);
  Future<void> remove(String key);
}

/// Production [_KeyValueStore] adapter backed by [SharedPreferencesWithCache].
class _SharedPrefsStore implements _KeyValueStore {
  final SharedPreferencesWithCache _prefs;

  _SharedPrefsStore(this._prefs);

  @override
  double? getDouble(String key) => _prefs.getDouble(key);

  @override
  Future<void> setDouble(String key, double value) => _prefs.setDouble(key, value);

  @override
  String? getString(String key) => _prefs.getString(key);

  @override
  Future<void> setString(String key, String value) => _prefs.setString(key, value);

  @override
  int? getInt(String key) => _prefs.getInt(key);

  @override
  Future<void> setInt(String key, int value) => _prefs.setInt(key, value);

  @override
  bool? getBool(String key) => _prefs.getBool(key);

  @override
  Future<void> setBool(String key, bool value) => _prefs.setBool(key, value);

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}

/// Pure-Dart [_KeyValueStore] backed by an in-memory map for unit testing without platform channels.
class _InMemoryStore implements _KeyValueStore {
  /// In-memory key-value dictionary simulating disk storage during tests.
  final Map<String, Object> _data;

  _InMemoryStore([
    Map<String, Object>? initial, // Optional pre-populated cache entries for test setup.
  ]) : _data = {...?initial};

  @override
  double? getDouble(String key) => (_data[key] as num?)?.toDouble();

  @override
  Future<void> setDouble(String key, double value) async => _data[key] = value;

  @override
  String? getString(String key) => _data[key] as String?;

  @override
  Future<void> setString(String key, String value) async => _data[key] = value;

  @override
  int? getInt(String key) => _data[key] as int?;

  @override
  Future<void> setInt(String key, int value) async => _data[key] = value;

  @override
  bool? getBool(String key) => _data[key] as bool?;

  @override
  Future<void> setBool(String key, bool value) async => _data[key] = value;

  @override
  Future<void> remove(String key) async => _data.remove(key);
}

sealed class CacheService {
  static late SharedPreferencesWithCache prefsWithCache;

  /// Active key-value backend (production prefs or test in-memory store).
  static late _KeyValueStore _store;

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
  static const _prayerSoundKey = 'prayer_notification_sound';
  static const _scheduleMetaKey = 'schedule_meta';

  /// Initializes [SharedPreferencesWithCache] and binds the production store before `runApp()`.
  static Future<void> init() async {
    prefsWithCache = await SharedPreferencesWithCache.create(
      cacheOptions: const SharedPreferencesWithCacheOptions(),
    );
    _store = _SharedPrefsStore(prefsWithCache);
  }

  /// Initializes an isolated in-memory backing store for unit tests.
  @visibleForTesting
  static void initForTesting([Map<String, Object>? initialValues]) {
    _store = _InMemoryStore(initialValues);
  }

  // --- Location ---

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
  static Future<void> cacheCalculationMethod(CalculationMethod? method) async {
    // Remove stored key in Auto mode so future launches resolve dynamically by country.
    if (method == null) {
      await _store.remove(_calcMethodKey);
    } else {
      await _store.setString(_calcMethodKey, method.name);
    }
  }

  /// Reads the persisted [CalculationMethod] override, or `null` if Auto mode is active.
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

  static Future<void> cacheHijriOffset(int offset) async =>
      await _store.setInt(_hijriOffsetKey, offset);

  static int getHijriOffset() => _store.getInt(_hijriOffsetKey) ?? 0;

  // --- Notifications Toggles ---

  static Future<void> cachePrayerToggle(bool val) async =>
      await _store.setBool(_prayerToggleKey, val);

  static bool getPrayerToggle() => _store.getBool(_prayerToggleKey) ?? false;

  static Future<void> cacheMorningNightAzkarToggle(bool val) async =>
      await _store.setBool(_solarToggleKey, val);

  static bool getMorningNightAzkarToggle() => _store.getBool(_solarToggleKey) ?? false;

  // --- Prayer Notification Sound ---

  static Future<void> cachePrayerNotificationSound(PrayerNotificationSound sound) async =>
      await _store.setString(_prayerSoundKey, sound.name);

  static PrayerNotificationSound getPrayerNotificationSound() {
    final saved = _store.getString(_prayerSoundKey);
    if (saved == null) return PrayerNotificationSound.systemDefault;

    for (final sound in PrayerNotificationSound.values) {
      if (sound.name == saved) return sound;
    }
    return PrayerNotificationSound.systemDefault;
  }

  // --- Notification Scheduler Fingerprint ---

  static Future<void> cacheScheduleFingerprint(ScheduleFingerprint fingerprint) async {
    await _store.setString(_scheduleMetaKey, jsonEncode(fingerprint.toJson()));
  }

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

  /// Removes the cached [ScheduleFingerprint] (called when notifications are cancelled/disabled).
  static Future<void> clearScheduleFingerprint() async {
    await _store.remove(_scheduleMetaKey);
  }
}
