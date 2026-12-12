import 'package:shared_preferences/shared_preferences.dart';

/// Abstraction over key-value storage so production uses [SharedPrefsStore]
/// while unit tests can swap in [InMemoryStore].
sealed class KeyValueStore {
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

/// Production [KeyValueStore] delegating directly to [SharedPreferencesWithCache],
/// which already maintains a synchronous write-through in-memory cache and serializes
/// Android DataStore writes on a single-threaded dispatcher.
class SharedPrefsStore implements KeyValueStore {
  final SharedPreferencesWithCache _prefs;

  SharedPrefsStore(this._prefs);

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

/// Pure-Dart [KeyValueStore] backed by an in-memory map for unit testing without platform channels.
class InMemoryStore implements KeyValueStore {
  final Map<String, Object> _data;

  InMemoryStore([Map<String, Object>? initial]) : _data = {...?initial};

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
