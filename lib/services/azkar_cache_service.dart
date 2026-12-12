import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:project_azkar/utils/enums.dart';

import '../pages/azkar/models/cached_category_progress.dart';
import 'cache_service.dart';
import 'key_value_store.dart';

/// Persists lifetime azkar repetition totals and daily per-category progress (morning/night only).
sealed class AzkarCacheService {
  static KeyValueStore get _store => CacheService.store;

  /// Key storing the cumulative lifetime repetition count across all categories.
  static const _lifetimeCountKey = 'azkarCount';

  /// Clock provider overridable in unit tests to simulate midnight rollovers.
  @visibleForTesting
  static DateTime Function() nowProvider = DateTime.now;

  /// Returns today's local calendar key (`YYYY-M-D`) using [nowProvider].
  ///
  /// Called internally by [cacheDailyProgress] and [getDailyProgress], and by Home Azkar
  /// widgets to detect midnight rollovers consistently.
  static String todayKey() {
    final now = nowProvider();
    return '${now.year}-${now.month}-${now.day}';
  }

  /// Builds the storage key for a daily category's serialized completion snapshot.
  ///
  /// Called internally by [cacheDailyProgress] and [getDailyProgress].
  static String _dailyKey(DuaTime duaTime) => 'daily_azkar_${duaTime.name}';

  // --- Lifetime Total ---

  /// Returns the user's cumulative lifetime azkar repetition total across all categories.
  ///
  /// Called by [addToLifetimeAzkarCount] and Home summary/progress widgets.
  static int getLifetimeAzkarCount() => _store.getInt(_lifetimeCountKey) ?? 0;

  /// Adds [delta] to the persisted lifetime azkar count, clamping at zero.
  ///
  /// Called by `AzkarCubit` whenever a zekr repetition is incremented or reset.
  static Future<void> addToLifetimeAzkarCount(int delta) async {
    if (delta == 0) return;
    final next = getLifetimeAzkarCount() + delta;
    await _store.setInt(_lifetimeCountKey, next < 0 ? 0 : next);
  }

  // --- Daily Per-Category Progress ---

  /// Saves today's [completedFlags] snapshot for [duaTime] if it supports daily persistence.
  ///
  /// Called by `AzkarCubit` when the user completes, skips, or resets items in Morning/Evening Azkar.
  static Future<void> cacheDailyProgress({
    required DuaTime duaTime,
    required List<bool> completedFlags,
  }) async {
    if (!duaTime.canPersistDaily) return;
    final payload = jsonEncode({
      'date': todayKey(),
      'items': completedFlags,
    });
    await _store.setString(_dailyKey(duaTime), payload);
  }

  /// Reads today's progress for [duaTime], clearing stale (previous-day) or corrupted cache automatically.
  ///
  /// Called by `AzkarCubit` when loading Morning/Evening Azkar and by `HomeAzkarGrid` to show progress.
  static CachedCategoryProgress getDailyProgress(DuaTime duaTime, int totalZekr) {
    if (!duaTime.canPersistDaily) {
      return CachedCategoryProgress.empty(totalZekr);
    }

    final key = _dailyKey(duaTime);
    final raw = _store.getString(key);
    if (raw == null) {
      return CachedCategoryProgress.empty(totalZekr);
    }

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;

      // Clear yesterday's (or older) progress automatically on date mismatch.
      if (decoded['date'] != todayKey()) {
        _store.remove(key);
        return CachedCategoryProgress.empty(totalZekr);
      }

      final rawItems = decoded['items'];
      if (rawItems is! List<dynamic> || rawItems.length != totalZekr) {
        // Invalidate stale cache if the underlying repository item count changed.
        _store.remove(key);
        return CachedCategoryProgress.empty(totalZekr);
      }

      var completed = 0;
      final completedFlags = List<bool>.generate(totalZekr, (i) {
        final rawItem = rawItems[i];
        if (rawItem is! bool) {
          throw const FormatException('Invalid cached zekr completion flag');
        }
        if (rawItem) completed++;
        return rawItem;
      });

      return CachedCategoryProgress(
        completedZekr: completed,
        totalZekr: totalZekr,
        completedFlags: completedFlags,
      );
    } catch (_) {
      // Self-heal corrupted cache so subsequent reads do not keep failing.
      _store.remove(key);
      return CachedCategoryProgress.empty(totalZekr);
    }
  }
}
