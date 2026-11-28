import 'dart:convert';

import 'package:adhan/adhan.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models/schedule_fingerprint.dart';
import '../data/models/user_location.dart';

abstract class _KeyValueStore {
  double? getDouble(String key);
  Future<void> setDouble(String key, double value);
  String? getString(String key);
  Future<void> setString(String key, String value);
  bool? getBool(String key);
  Future<void> setBool(String key, bool value);
  Future<void> remove(String key);
  Future<void> clear();
}

class _SharedPrefsStore implements _KeyValueStore {
  final SharedPreferencesWithCache _prefs;
  _SharedPrefsStore(this._prefs);

  @override
  double? getDouble(String key) => _prefs.getDouble(key);

  @override
  Future<void> setDouble(String key, double value) =>
      _prefs.setDouble(key, value);

  @override
  String? getString(String key) => _prefs.getString(key);

  @override
  Future<void> setString(String key, String value) =>
      _prefs.setString(key, value);

  @override
  bool? getBool(String key) => _prefs.getBool(key);

  @override
  Future<void> setBool(String key, bool value) => _prefs.setBool(key, value);

  @override
  Future<void> remove(String key) => _prefs.remove(key);

  @override
  Future<void> clear() => _prefs.clear();
}

class _InMemoryStore implements _KeyValueStore {
  final Map<String, Object> _data;
  _InMemoryStore([Map<String, Object>? initial]) : _data = {...?initial};

  @override
  double? getDouble(String key) => (_data[key] as num?)?.toDouble();

  @override
  Future<void> setDouble(String key, double value) async =>
      _data[key] = value;

  @override
  String? getString(String key) => _data[key] as String?;

  @override
  Future<void> setString(String key, String value) async =>
      _data[key] = value;

  @override
  bool? getBool(String key) => _data[key] as bool?;

  @override
  Future<void> setBool(String key, bool value) async => _data[key] = value;

  @override
  Future<void> remove(String key) async => _data.remove(key);

  @override
  Future<void> clear() async => _data.clear();
}

sealed class CacheService {
  static late SharedPreferencesWithCache prefsWithCache;
  static late _KeyValueStore _store;

  static const _latKey = 'user_lat';
  static const _lngKey = 'user_lng';
  static const _cityKey = 'user_city';
  static const _countryKey = 'user_country';
  static const _countryCodeKey = 'user_country_code';
  static const _locationSourceKey = 'user_location_source';
  static const _calcMethodKey = 'calc_method';
  static const _scheduleMetaKey = 'schedule_meta';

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

  static Future<void> clear() async {
    await _store.clear();
  }

  // --- Location ---

  static Future<void> cacheUserLocation(UserLocation location) async {
    await _store.setDouble(_latKey, location.latitude);
    await _store.setDouble(_lngKey, location.longitude);
    await _store.setString(_cityKey, location.city);
    await _store.setString(_countryKey, location.country);
    await _store.setString(_locationSourceKey, location.source.name);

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

    if (lat == null || lng == null || city == null || country == null) {
      return null;
    }

    final rawSource = _store.getString(_locationSourceKey);
    final parsedSource = LocationSource.fromStorage(rawSource);
    // Any non-manual location loaded from disk is cached GPS until live GPS succeeds.
    final effectiveSource = parsedSource == LocationSource.manual
        ? LocationSource.manual
        : LocationSource.cachedGps;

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

  static Future<void> cacheCalculationMethod(CalculationMethod? method) async {
    if (method == null) {
      await _store.remove(_calcMethodKey);
    } else {
      await _store.setString(_calcMethodKey, method.name);
    }
  }

  static CalculationMethod? getCalculationMethod() {
    final saved = _store.getString(_calcMethodKey);
    if (saved == null) return null;
    for (final method in CalculationMethod.values) {
      if (method.name == saved) return method;
    }
    return null;
  }

  // --- Notifications Toggles ---

  static Future<void> cachePrayerToggle(bool val) async =>
      await _store.setBool('toggle_prayers', val);
  static bool getPrayerToggle() => _store.getBool('toggle_prayers') ?? false;

  static Future<void> cacheDailyAzkarToggle(bool val) async =>
      await _store.setBool('toggle_daily', val);
  static bool getDailyAzkarToggle() =>
      _store.getBool('toggle_daily') ?? false;

  static Future<void> cacheMorningNightAzkarToggle(bool val) async =>
      await _store.setBool('toggle_solar', val);
  static bool getMorningNightAzkarToggle() =>
      _store.getBool('toggle_solar') ?? false;

  // --- Notification Scheduler Fingerprint ---

  static Future<void> cacheScheduleFingerprint(
    ScheduleFingerprint fingerprint,
  ) async {
    await _store.setString(
      _scheduleMetaKey,
      jsonEncode(fingerprint.toJson()),
    );
    await _removeLegacyScheduleKeys();
  }

  static ScheduleFingerprint? getScheduleFingerprint() {
    final raw = _store.getString(_scheduleMetaKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return ScheduleFingerprint.tryFromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearScheduleFingerprint() async {
    await _store.remove(_scheduleMetaKey);
    await _removeLegacyScheduleKeys();
  }

  static Future<void> _removeLegacyScheduleKeys() async {
    await _store.remove('last_scheduled_date');
    await _store.remove('sched_lat');
    await _store.remove('sched_lng');
  }
}
