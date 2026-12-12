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

/// Production [KeyValueStore] backed by [SharedPreferencesWithCache] with a
/// synchronous write-through overlay and serialized disk write queue.
class SharedPrefsStore implements KeyValueStore {
  final SharedPreferencesWithCache _prefs;

  /// In-memory write-through values so immediate reads never lag behind async disk writes.
  final Map<String, Object> _overlay = {};

  /// Keys removed during this session whose disk deletion may still be queued.
  final Set<String> _removed = {};

  /// Serializes disk writes in call order so rapid updates never race out of order.
  Future<void> _writeQueue = Future<void>.value();

  SharedPrefsStore(this._prefs);

  /// Queues a disk write/remove [task] behind [_writeQueue] so rapid updates never race out of order.
  ///
  /// Called internally by [setDouble], [setString], [setInt], [setBool], and [remove].
  Future<void> _enqueue(Future<void> Function() task) {
    final next = _writeQueue.then((_) => task());
    _writeQueue = next.catchError((_) {});
    return next;
  }

  /// Reads a pending in-session value from [_overlay], returning `null` if deleted in [_removed].
  ///
  /// Called internally by [getString], [getInt], and [getBool].
  T? _readOverlay<T>(String key) {
    if (_removed.contains(key)) return null;
    if (_overlay.containsKey(key)) return _overlay[key] as T?;
    return null;
  }

  /// Returns `true` when [key] has an in-session write or deletion shadowing [_prefs].
  ///
  /// Called internally by [getString], [getInt], and [getBool].
  bool _hasOverride(String key) => _removed.contains(key) || _overlay.containsKey(key);

  @override
  double? getDouble(String key) {
    if (_removed.contains(key)) return null;
    if (_overlay.containsKey(key)) return (_overlay[key] as num?)?.toDouble();
    return _prefs.getDouble(key);
  }

  @override
  Future<void> setDouble(String key, double value) {
    _removed.remove(key);
    _overlay[key] = value;
    return _enqueue(() => _prefs.setDouble(key, value));
  }

  @override
  String? getString(String key) =>
      _hasOverride(key) ? _readOverlay<String>(key) : _prefs.getString(key);

  @override
  Future<void> setString(String key, String value) {
    _removed.remove(key);
    _overlay[key] = value;
    return _enqueue(() => _prefs.setString(key, value));
  }

  @override
  int? getInt(String key) =>
      _hasOverride(key) ? _readOverlay<int>(key) : _prefs.getInt(key);

  @override
  Future<void> setInt(String key, int value) {
    _removed.remove(key);
    _overlay[key] = value;
    return _enqueue(() => _prefs.setInt(key, value));
  }

  @override
  bool? getBool(String key) =>
      _hasOverride(key) ? _readOverlay<bool>(key) : _prefs.getBool(key);

  @override
  Future<void> setBool(String key, bool value) {
    _removed.remove(key);
    _overlay[key] = value;
    return _enqueue(() => _prefs.setBool(key, value));
  }

  @override
  Future<void> remove(String key) {
    _overlay.remove(key);
    _removed.add(key);
    return _enqueue(() => _prefs.remove(key));
  }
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
