import 'package:flutter_test/flutter_test.dart';
import 'package:project_azkar/data/models/dua_model.dart';
import 'package:project_azkar/pages/azkar/cubits/azkar_cubit.dart';
import 'package:project_azkar/pages/azkar/models/saved_zekr_entry.dart';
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
      entries: const [
        SavedZekrEntry(isCompleted: true, readReps: 1),
        SavedZekrEntry(isCompleted: false, readReps: 0),
      ],
    );

    final cubit = AzkarCubit(initialSupplications: _sampleDuas(), duaTime: DuaTime.day);
    addTearDown(cubit.close);

    expect(cubit.state.items[0].isCompleted, true);
    expect(cubit.state.items[0].currentCount, 0);
    expect(cubit.state.items[1].isCompleted, false);
    expect(cubit.state.items[1].currentCount, 3);
  });

  test('non-daily categories start fresh without daily cache while updating lifetime total', () async {
    final duas = _sampleDuas();
    final firstSession = AzkarCubit(initialSupplications: duas, duaTime: DuaTime.afterPrayer);
    firstSession.skipZekr(duas[0]);
    expect(firstSession.state.completedZekr, 1);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 1);
    expect(AzkarCacheService.getDailyProgress(DuaTime.afterPrayer, 2).completedZekr, 0);
    await firstSession.close();

    // Re-opening afterPrayer resets session progress while keeping lifetime total.
    final secondSession = AzkarCubit(
      initialSupplications: _sampleDuas(),
      duaTime: DuaTime.beforeSleep,
    );
    addTearDown(secondSession.close);
    expect(secondSession.state.completedZekr, 0);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 1);
  });

  test('partial taps on multi-rep zekr do not persist daily progress or lifetime count', () {
    final duas = _sampleDuas();
    final cubit = AzkarCubit(initialSupplications: duas, duaTime: DuaTime.day);
    addTearDown(cubit.close);

    cubit.decrementCount(duas[1]); // 3 -> 2
    cubit.decrementCount(duas[1]); // 2 -> 1

    expect(cubit.state.items[1].currentCount, 1);
    expect(cubit.state.items[1].isCompleted, false);
    expect(cubit.state.sessionRepsRead, 0);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 0);
    expect(AzkarCacheService.getDailyProgress(DuaTime.day, 2).completedZekr, 0);
  });

  test('completing last zekr updates lifetime count before emitting unreadItems.isEmpty', () async {
    final duas = _sampleDuas();
    final cubit = AzkarCubit(initialSupplications: duas, duaTime: DuaTime.day);
    addTearDown(cubit.close);

    int? lifetimeAtCompletionEmit;
    final sub = cubit.stream.listen((state) {
      if (state.unreadItems.isEmpty) {
        lifetimeAtCompletionEmit = AzkarCacheService.getLifetimeAzkarCount();
      }
    });
    addTearDown(sub.cancel);

    cubit.decrementCount(duas[0]); // +1
    cubit.decrementCount(duas[1]); // 3 -> 2
    cubit.decrementCount(duas[1]); // 2 -> 1
    cubit.decrementCount(duas[1]); // 1 -> 0 (+3, total = 4)

    await pumpEventQueue();
    expect(lifetimeAtCompletionEmit, 4);
  });

  test('skipZekr, undoCount, and restoreAllRead preserve lifetime reps and update daily state', () {
    final duas = _sampleDuas();
    final cubit = AzkarCubit(initialSupplications: duas, duaTime: DuaTime.day);
    addTearDown(cubit.close);

    cubit.skipZekr(duas[1]);
    expect(cubit.state.items[1].isCompleted, true);
    expect(cubit.state.sessionRepsRead, 3);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 3);
    expect(AzkarCacheService.getDailyProgress(DuaTime.day, 2).completedZekr, 1);

    cubit.undoCount(duas[1]);
    expect(cubit.state.items[1].isCompleted, false);
    expect(cubit.state.items[1].currentCount, 3);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 3);
    expect(AzkarCacheService.getDailyProgress(DuaTime.day, 2).completedZekr, 0);

    cubit.skipZekr(duas[0]);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 4);
    cubit.restoreAllRead();
    expect(cubit.state.completedZekr, 0);
    expect(cubit.state.showReadList, false);
    expect(AzkarCacheService.getLifetimeAzkarCount(), 4);
    expect(AzkarCacheService.getDailyProgress(DuaTime.day, 2).completedZekr, 0);
  });

  test('decrementSingleCount handles recount without adding reps and handles last-card reset', () {
    final duas = _sampleDuas();
    final cubit = AzkarCubit(initialSupplications: duas, duaTime: DuaTime.day);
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
}
