import 'package:flutter_test/flutter_test.dart';
import 'package:project_azkar/data/models/dua_model.dart';
import 'package:project_azkar/pages/azkar/cubits/azkar_cubit.dart';
import 'package:project_azkar/services/azkar_cache_service.dart';
import 'package:project_azkar/services/cache_service.dart';
import 'package:project_azkar/utils/enums.dart';

List<DuaModel> _sampleDuas() => [
  DuaModel(reps: 1, dua: 'ذكر ١', source: 'سنة', benefit: 'فضل ١'),
  DuaModel(reps: 3, dua: 'ذكر ٢', source: 'سنة', benefit: 'فضل ٢'),
];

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

  test('DuaTime.day hydrates completed items at 0 and uncompleted at full targetCount', () async {
    await AzkarCacheService.cacheDailyProgress(
      duaTime: DuaTime.day,
      completedFlags: const [true, false],
    );

    final cubit = AzkarCubit(initialSupplications: _sampleDuas(), duaTime: DuaTime.day);
    addTearDown(cubit.close);

    expect(cubit.state.completedZekr, 1);
    expect(cubit.state.totalCategoryReps, 4);
    expect(cubit.state.hasUnreadItems, true);
    expect(cubit.state.items[0].index, 0);
    expect(cubit.state.items[0].isCompleted, true);
    expect(cubit.state.items[0].currentCount, 0);
    expect(cubit.state.items[1].index, 1);
    expect(cubit.state.items[1].isCompleted, false);
    expect(cubit.state.items[1].currentCount, 3);
  });

  test('non-daily categories start fresh without daily cache while updating lifetime total', () async {
    final firstSession = AzkarCubit(
      initialSupplications: _sampleDuas(),
      duaTime: DuaTime.afterPrayer,
    );
    firstSession.skipZekr(0);
    expect(firstSession.state.completedZekr, 1);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 1);
    expect(AzkarCacheService.getDailyProgress(DuaTime.afterPrayer, 2).completedZekr, 0);
    await firstSession.close();

    // Re-opening non-daily categories resets session progress while keeping lifetime total.
    final secondSession = AzkarCubit(
      initialSupplications: _sampleDuas(),
      duaTime: DuaTime.beforeSleep,
    );
    addTearDown(secondSession.close);
    expect(secondSession.state.completedZekr, 0);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 1);
  });

  test('partial taps on multi-rep zekr do not persist daily progress or lifetime count', () {
    final cubit = AzkarCubit(initialSupplications: _sampleDuas(), duaTime: DuaTime.day);
    addTearDown(cubit.close);

    cubit.decrementCount(1); // 3 -> 2
    cubit.decrementCount(1); // 2 -> 1

    expect(cubit.state.items[1].currentCount, 1);
    expect(cubit.state.items[1].isCompleted, false);
    expect(cubit.state.items[1].canUndo, true);
    expect(cubit.state.sessionRepsRead, 0);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 0);
    expect(AzkarCacheService.getDailyProgress(DuaTime.day, 2).completedZekr, 0);
  });

  test('completing last zekr updates lifetime count before emitting hasUnreadItems == false', () async {
    final cubit = AzkarCubit(initialSupplications: _sampleDuas(), duaTime: DuaTime.day);
    addTearDown(cubit.close);

    int? lifetimeAtCompletionEmit;
    final sub = cubit.stream.listen((state) {
      if (!state.hasUnreadItems) {
        lifetimeAtCompletionEmit = AzkarCacheService.getLifetimeAzkarCount();
      }
    });
    addTearDown(sub.cancel);

    cubit.decrementCount(0); // +1
    cubit.decrementCount(1); // 3 -> 2
    cubit.decrementCount(1); // 2 -> 1
    cubit.decrementCount(1); // 1 -> 0 (+3, total = 4)

    await pumpEventQueue();
    expect(lifetimeAtCompletionEmit, 4);
    expect(cubit.state.completedZekr, 2);
    expect(cubit.state.unreadItems, isEmpty);
  });

  test('skipZekr, undoCount, and restoreAllRead preserve lifetime reps and update daily state', () {
    final cubit = AzkarCubit(initialSupplications: _sampleDuas(), duaTime: DuaTime.day);
    addTearDown(cubit.close);

    cubit.skipZekr(1);
    expect(cubit.state.items[1].isCompleted, true);
    expect(cubit.state.completedZekr, 1);
    expect(cubit.state.sessionRepsRead, 3);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 3);
    expect(AzkarCacheService.getDailyProgress(DuaTime.day, 2).completedZekr, 1);

    cubit.undoCount(1);
    expect(cubit.state.items[1].isCompleted, false);
    expect(cubit.state.items[1].currentCount, 3);
    expect(cubit.state.completedZekr, 0);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 3);
    expect(AzkarCacheService.getDailyProgress(DuaTime.day, 2).completedZekr, 0);

    cubit.skipZekr(0);
    // Partially tap item 1 (3 -> 2) before restoring all completed items.
    cubit.decrementCount(1);
    expect(cubit.state.items[1].currentCount, 2);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 4);

    cubit.restoreAllRead();
    // Completed item 0 resets to unread, while partially-tapped item 1 stays at 2.
    expect(cubit.state.completedZekr, 0);
    expect(cubit.state.items[0].isCompleted, false);
    expect(cubit.state.items[0].currentCount, 1);
    expect(cubit.state.items[1].currentCount, 2);
    expect(cubit.state.showReadList, false);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 4);
    expect(AzkarCacheService.getDailyProgress(DuaTime.day, 2).completedZekr, 0);
  });

  test('decrementSingleCount handles recount without adding reps and handles last-card reset', () {
    final cubit = AzkarCubit(initialSupplications: _sampleDuas(), duaTime: DuaTime.day);
    addTearDown(cubit.close);

    // Complete card 0 (1 rep) with willAutoAdvance: true -> recountRemaining becomes 0 briefly.
    expect(cubit.decrementSingleCount(0, willAutoAdvance: true), true);
    expect(cubit.state.items[0].isCompleted, true);
    expect(cubit.state.items[0].singleDisplayCount, 0);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 1);

    // Swiping away resets recountRemaining to targetCount.
    cubit.resetRecount(0);
    expect(cubit.state.items[0].singleDisplayCount, 1);

    // Recounting a completed 1-rep card with willAutoAdvance: false never sticks at 0.
    expect(cubit.decrementSingleCount(0, willAutoAdvance: false), true);
    expect(cubit.state.items[0].singleDisplayCount, 1);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 1);
    expect(cubit.state.sessionRepsRead, 1);

    // Last card (3 reps) with willAutoAdvance: false resets immediately to targetCount on completion.
    expect(cubit.decrementSingleCount(1, willAutoAdvance: false), false); // 3 -> 2
    expect(cubit.decrementSingleCount(1, willAutoAdvance: false), false); // 2 -> 1
    expect(cubit.decrementSingleCount(1, willAutoAdvance: false), true); // 1 -> 0 -> reset to 3
    expect(cubit.state.items[1].isCompleted, true);
    expect(cubit.state.items[1].singleDisplayCount, 3);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 4);
  });

  test('toggleList skips redundant emits and AzkarState supports value equality', () async {
    final cubit = AzkarCubit(initialSupplications: _sampleDuas(), duaTime: DuaTime.day);
    addTearDown(cubit.close);

    final emitted = <AzkarState>[];
    final sub = cubit.stream.listen(emitted.add);
    addTearDown(sub.cancel);

    cubit.toggleList(false); // Already false -> no emit
    cubit.toggleList(true); // Changes to true -> 1 emit
    cubit.toggleList(true); // Already true -> no emit

    await pumpEventQueue();
    expect(emitted.length, 1);
    expect(emitted.first.showReadList, true);
  });

  test('index-based actions ignore out-of-range indices and clamp reps < 1', () {
    final cubit = AzkarCubit(
      initialSupplications: [DuaModel(reps: 0, dua: 'ذكر', source: 'سنة', benefit: '')],
      duaTime: DuaTime.day,
    );
    addTearDown(cubit.close);

    // Clamped reps: 0 -> 1 so item is completable.
    expect(cubit.state.items[0].targetCount, 1);
    expect(cubit.state.items[0].currentCount, 1);

    // Out-of-bounds indices are safely ignored.
    cubit.decrementCount(-1);
    cubit.skipZekr(99);
    cubit.undoCount(99);
    expect(cubit.state.completedZekr, 0);

    cubit.decrementCount(0);
    expect(cubit.state.completedZekr, 1);

    cubit.undoCount(0);
    expect(cubit.state.completedZekr, 0);

    cubit.skipZekr(0);
    expect(cubit.state.completedZekr, 1);
  });

  test('closed cubit ignores late mutations without writing to cache', () async {
    final cubit = AzkarCubit(initialSupplications: _sampleDuas(), duaTime: DuaTime.day);
    await cubit.close();

    cubit.decrementCount(0);
    cubit.skipZekr(1);
    cubit.restoreAllRead();

    expect(AzkarCacheService.getLifetimeAzkarCount(), 0);
    expect(AzkarCacheService.getDailyProgress(DuaTime.day, 2).completedZekr, 0);
  });
}
