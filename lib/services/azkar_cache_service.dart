import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:project_azkar/utils/enums.dart';

import '../pages/azkar/models/daily_azkar_progress.dart';
import '../pages/azkar/models/saved_zekr_entry.dart';
import 'cache_service.dart';
import 'key_value_store.dart';

/// Persists lifetime azkar repetition totals and daily per-category progress (morning/night only).
sealed class AzkarCacheService {
  static KeyValueStore get _store => CacheService.store;

  static const _lifetimeCountKey = 'azkarCount';

  /// Clock provider overridable in unit tests to simulate midnight rollovers.
  @visibleForTesting
  static DateTime Function() nowProvider = DateTime.now;

  static String _todayKey() {
    final now = nowProvider();
    return '${now.year}-${now.month}-${now.day}';
  }

  static String _dailyKey(DuaTime duaTime) => 'daily_azkar_${duaTime.name}';

  // --- Lifetime Total ---

  static int getLifetimeAzkarCount() => _store.getInt(_lifetimeCountKey) ?? 0;

  /// Adds [delta] to the persisted lifetime azkar count, clamping at zero.
  static Future<void> addToLifetimeAzkarCount(int delta) async {
    if (delta == 0) return;
    final next = getLifetimeAzkarCount() + delta;
    await _store.setInt(_lifetimeCountKey, next < 0 ? 0 : next);
  }

  // --- Daily Per-Category Progress ---

  /// Saves today's [entries] snapshot for [duaTime] if it supports daily persistence.
  static Future<void> cacheDailyProgress({
    required DuaTime duaTime,
    required List<SavedZekrEntry> entries,
  }) async {
    if (!duaTime.canPersistDaily) return;
    final payload = jsonEncode({
      'date': _todayKey(),
      'items': entries.map((e) => e.toJson()).toList(),
    });
    await _store.setString(_dailyKey(duaTime), payload);
  }

  /// Reads today's progress for [duaTime], clearing stale data on date or length mismatch.
  static DailyAzkarProgress getDailyProgress(DuaTime duaTime, int totalZekr) {
    if (!duaTime.canPersistDaily) {
      return DailyAzkarProgress(
        completedZekr: 0,
        totalZekr: totalZekr,
        entries: const [],
      );
    }

    final raw = _store.getString(_dailyKey(duaTime));
    if (raw == null) {
      return DailyAzkarProgress(
        completedZekr: 0,
        totalZekr: totalZekr,
        entries: const [],
      );
    }

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      // Clear yesterday's (or older) progress automatically on date mismatch.
      if (decoded['date'] != _todayKey()) {
        _store.remove(_dailyKey(duaTime));
        return DailyAzkarProgress(
          completedZekr: 0,
          totalZekr: totalZekr,
          entries: const [],
        );
      }

      final rawItems = decoded['items'] as List<dynamic>? ?? [];
      final entries = rawItems
          .map((e) => SavedZekrEntry.fromJson(e as Map<String, dynamic>))
          .toList();

      // Invalidate stale cache if the underlying repository item count changed.
      if (entries.length != totalZekr) {
        _store.remove(_dailyKey(duaTime));
        return DailyAzkarProgress(
          completedZekr: 0,
          totalZekr: totalZekr,
          entries: const [],
        );
      }

      final completed = entries.where((e) => e.isCompleted).length;
      // final totalReps = entries.fold<int>(0, (sum, e) => sum + e.readReps);

      return DailyAzkarProgress(
        completedZekr: completed,
        totalZekr: totalZekr,
        // totalRepsRead: totalReps,
        entries: entries,
      );
    } catch (_) {
      return DailyAzkarProgress(
        completedZekr: 0,
        totalZekr: totalZekr,
        entries: const [],
      );
    }
  }
}
