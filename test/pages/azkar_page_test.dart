import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_azkar/data/models/dua_model.dart';
import 'package:project_azkar/data/repos/azkar/zekr_repo.dart';
import 'package:project_azkar/pages/azkar/azkar_list.dart';
import 'package:project_azkar/pages/azkar/azkar_page.dart';
import 'package:project_azkar/pages/azkar/completion_page.dart';
import 'package:project_azkar/pages/home/widgets/home_azkar_grid.dart';
import 'package:project_azkar/services/azkar_cache_service.dart';
import 'package:project_azkar/services/cache_service.dart';
import 'package:project_azkar/utils/enums.dart';

List<DuaModel> _testDuas() => [
  DuaModel(reps: 1, dua: 'الذكر الأول', source: 'سنة', benefit: 'فضل ١'),
  DuaModel(reps: 1, dua: 'الذكر الثاني', source: 'سنة', benefit: 'فضل ٢'),
  DuaModel(reps: 2, dua: 'الذكر الثالث', source: 'سنة', benefit: 'فضل ٣'),
];

Widget _wrapWithRtlApp(Widget home) {
  return MaterialApp(
    home: Directionality(textDirection: TextDirection.rtl, child: home),
  );
}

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

  testWidgets(
    'switching ChoiceChip mid-exit animation commits cleanly and popping back does not crash',
    (tester) async {
      int? returnedReps;
      final duas = _testDuas();

      await tester.pumpWidget(
        _wrapWithRtlApp(
          Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  returnedReps = await Navigator.push<int>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AzkarPage(
                        allSupplications: duas,
                        title: 'أذكار الصباح',
                        duaTime: DuaTime.day,
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Tap first 1-rep card in AzkarList -> starts 450ms fade/collapse exit animation.
      final firstListCard = find.descendant(
        of: find.byType(AzkarList),
        matching: find.text('الذكر الأول'),
      );
      await tester.tap(firstListCard);
      await tester.pump(const Duration(milliseconds: 50));

      // Immediately switch to the completed filter chip while card is still fading out.
      await tester.tap(find.text('تمت قراءتها'));
      await tester.pumpAndSettle();

      // The flushed item should already appear in the completed list.
      expect(firstListCard, findsOneWidget);
      expect(AzkarCacheService.getLifetimeAzkarCount(), 1);

      // Popping back must succeed without any deactivated-context exception.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      expect(returnedReps, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'switching from List to Single tab mid-exit animation flushes card state before Single builds',
    (tester) async {
      final duas = _testDuas();

      await tester.pumpWidget(
        _wrapWithRtlApp(
          AzkarPage(
            allSupplications: duas,
            title: 'أذكار الصباح',
            duaTime: DuaTime.day,
          ),
        ),
      );

      // Tap first 1-rep card in AzkarList -> mid-exit animation.
      final firstListCard = find.descendant(
        of: find.byType(AzkarList),
        matching: find.text('الذكر الأول'),
      );
      await tester.tap(firstListCard);
      await tester.pump(const Duration(milliseconds: 50));

      // Switch to Single ("بطاقات") immediately.
      await tester.tap(find.text('بطاقات'));
      await tester.pumpAndSettle();

      // Progress should already reflect 1/3 completed and lifetime total updated.
      expect(find.text('1/3'), findsOneWidget);
      expect(AzkarCacheService.getLifetimeAzkarCount(), 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AzkarSingle restores its saved index across tab switches and advances if completed in List',
    (tester) async {
      final duas = _testDuas();

      await tester.pumpWidget(
        _wrapWithRtlApp(
          AzkarPage(
            allSupplications: duas,
            title: 'أذكار الصباح',
            duaTime: DuaTime.day,
          ),
        ),
      );

      // Enter Single tab -> starts on card 1 (index 0).
      await tester.tap(find.text('بطاقات'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 3'), findsOneWidget);

      // Swipe in RTL (drag right to move to next page: card 2).
      await tester.drag(find.byType(PageView), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);

      // Switch to List and back to Single without completing card 2 -> restores card 2.
      await tester.tap(find.text('قائمة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('بطاقات'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 3'), findsOneWidget);

      // Switch to List, complete card 2 ("الذكر الثاني"), then switch back -> jumps to first unread (card 1).
      await tester.tap(find.text('قائمة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('الذكر الثاني'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('بطاقات'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 3'), findsOneWidget);
    },
  );

  testWidgets(
    'recounting a 100%-completed category in AzkarSingle advances smoothly and never sticks at 0',
    (tester) async {
      final duas = [
        DuaModel(reps: 1, dua: 'ذكر مكتمل ١', source: 'سنة', benefit: ''),
        DuaModel(reps: 1, dua: 'ذكر مكتمل ٢', source: 'سنة', benefit: ''),
      ];
      await AzkarCacheService.cacheDailyProgress(
        duaTime: DuaTime.day,
        completedFlags: const [true, true],
      );

      await tester.pumpWidget(
        _wrapWithRtlApp(
          AzkarPage(
            allSupplications: duas,
            title: 'أذكار الصباح',
            duaTime: DuaTime.day,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Single tab (starts on card 0, completed 1-rep zekr).
      await tester.tap(find.text('بطاقات'));
      await tester.pumpAndSettle();

      expect(find.text('1 / 2'), findsOneWidget);

      // Tap the central counter button (size 90x90) on card 0 (1-rep completed card).
      final counterFinder = find.byWidgetPredicate(
        (w) => w is Container && w.constraints?.maxWidth == 90 && w.constraints?.maxHeight == 90,
      );
      await tester.tap(counterFinder);
      await tester.pumpAndSettle();

      // Should have auto-advanced to card 2 and NOT stayed stuck at 0 on card 1.
      expect(find.text('2 / 2'), findsOneWidget);

      // Tapping on the last card (card 2, 1-rep) resets immediately to 1 and stays on card 2.
      await tester.tap(counterFinder);
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      expect(AzkarCacheService.getLifetimeAzkarCount(), 0);
    },
  );

  testWidgets('CompletionPage popped before 500ms cancels its timer cleanly', (tester) async {
    await AzkarCacheService.addToLifetimeAzkarCount(10);

    await tester.pumpWidget(
      _wrapWithRtlApp(
        Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const CompletionPage(
                      categoryTitle: 'أذكار الصباح',
                      totalRead: 5,
                      addedInSession: 5,
                    ),
                  ),
                );
              },
              child: const Text('Complete'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Complete'));
    // Let the 300ms route push finish while the 500ms roll-up Timer is still pending.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.text('العودة للرئيسية'));
    await tester.pumpAndSettle();

    // Passing here confirms CompletionPage.dispose() cancelled _rollUpTimer cleanly.
    expect(find.text('Complete'), findsOneWidget);
  });

  testWidgets('HomeAzkarGrid ignores rapid double-tap and resets daily progress after midnight', (
    tester,
  ) async {
    final morningCount = ZekrRepo.getAzkarByTime(DuaTime.day).length;
    await AzkarCacheService.cacheDailyProgress(
      duaTime: DuaTime.day,
      completedFlags: List<bool>.filled(morningCount, false)..[0] = true,
    );

    await tester.pumpWidget(
      _wrapWithRtlApp(
        const Scaffold(
          body: CustomScrollView(slivers: [HomeAzkarGrid()]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify cached progress is shown on the morning card (1/<total> مكتمل).
    expect(find.text('1/$morningCount مكتمل'), findsOneWidget);

    // Simulate midnight rollover and app resume.
    fakeNow = DateTime(2026, 12, 8, 0, 5);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    // Subtitle falls back to the default morning subtitle after midnight reset.
    expect(find.text('بداية يوم مبارك'), findsOneWidget);

    // Rapid double-tap on the morning card should push only ONE AzkarPage route.
    final morningCard = find.text('أذكار الصباح');
    await tester.tap(morningCard);
    await tester.tap(morningCard, warnIfMissed: false);
    await tester.pumpAndSettle();

    // Popping once must land straight back on Home (proving only one AzkarPage was pushed).
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('أذكار المساء'), findsOneWidget);
  });
}
