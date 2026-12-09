import 'package:flutter_test/flutter_test.dart';
import 'package:project_azkar/services/azkar_cache_service.dart';
import 'package:project_azkar/services/cache_service.dart';
import 'package:project_azkar/utils/enums.dart';

void main() {
  late DateTime fakeNow;

  setUp(() {
    CacheService.initForTesting();
    fakeNow = DateTime(2026, 12, 7, 10, 0);
    AzkarCacheService.nowProvider = () => fakeNow;
  });

  tearDown(() {
    AzkarCacheService.nowProvider = DateTime.now;
  });

  test('todayKey reflects nowProvider', () {
    expect(AzkarCacheService.todayKey(), '2026-12-7');
    fakeNow = DateTime(2026, 12, 8, 0, 1);
    expect(AzkarCacheService.todayKey(), '2026-12-8');
  });

  test('lifetime count starts at 0, accumulates deltas, ignores 0, and clamps at 0', () async {
    expect(AzkarCacheService.getLifetimeAzkarCount(), 0);

    await AzkarCacheService.addToLifetimeAzkarCount(0);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 0);

    await AzkarCacheService.addToLifetimeAzkarCount(12);
    await AzkarCacheService.addToLifetimeAzkarCount(33);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 45);

    await AzkarCacheService.addToLifetimeAzkarCount(-100);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 0);
  });

  test('morning and night azkar persist and read back daily progress', () async {
    const flags = [true, false];

    await AzkarCacheService.cacheDailyProgress(duaTime: DuaTime.day, completedFlags: flags);
    await AzkarCacheService.cacheDailyProgress(duaTime: DuaTime.night, completedFlags: flags);

    final dayProgress = AzkarCacheService.getDailyProgress(DuaTime.day, 2);
    expect(dayProgress.completedZekr, 1);
    expect(dayProgress.totalZekr, 2);
    expect(dayProgress.completedFlags, [true, false]);

    final nightProgress = AzkarCacheService.getDailyProgress(DuaTime.night, 2);
    expect(nightProgress.completedZekr, 1);
    expect(nightProgress.completedFlags, [true, false]);
  });

  test('afterPrayer, beforeSleep, and afterSleep never persist or read daily progress', () async {
    for (final duaTime in [DuaTime.afterPrayer, DuaTime.beforeSleep, DuaTime.afterSleep]) {
      await AzkarCacheService.cacheDailyProgress(duaTime: duaTime, completedFlags: const [true]);
      final progress = AzkarCacheService.getDailyProgress(duaTime, 1);
      expect(progress.completedZekr, 0);
      expect(progress.completedFlags, isEmpty);
    }
  });

  test('date rollover past midnight clears stale daily progress', () async {
    await AzkarCacheService.cacheDailyProgress(duaTime: DuaTime.day, completedFlags: const [true]);
    expect(AzkarCacheService.getDailyProgress(DuaTime.day, 1).completedZekr, 1);

    fakeNow = DateTime(2026, 12, 8, 0, 5);
    final rolledOver = AzkarCacheService.getDailyProgress(DuaTime.day, 1);
    expect(rolledOver.completedZekr, 0);
    expect(rolledOver.completedFlags, isEmpty);
  });

  test('entry length mismatch invalidates stale daily cache', () async {
    await AzkarCacheService.cacheDailyProgress(
      duaTime: DuaTime.night,
      completedFlags: const [true],
    );

    final mismatched = AzkarCacheService.getDailyProgress(DuaTime.night, 3);
    expect(mismatched.completedZekr, 0);
    expect(mismatched.completedFlags, isEmpty);

    // Confirm invalidation removed the stale key so even querying with old length stays 0.
    expect(AzkarCacheService.getDailyProgress(DuaTime.night, 1).completedZekr, 0);
  });

  test('corrupted JSON cache is removed automatically on first failed read', () async {
    await CacheService.store.setString('daily_azkar_day', '{not-valid-json');

    final progress = AzkarCacheService.getDailyProgress(DuaTime.day, 2);
    expect(progress.completedZekr, 0);
    expect(progress.completedFlags, isEmpty);
    expect(CacheService.store.getString('daily_azkar_day'), isNull);
  });
}
