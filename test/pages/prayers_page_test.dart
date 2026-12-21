import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:project_azkar/data/repos/prayers_repo.dart';
import 'package:project_azkar/pages/prayers/prayer_details.dart';
import 'package:project_azkar/pages/prayers/view.dart';
import 'package:project_azkar/utils/app_images.dart';
import 'package:project_azkar/utils/enums.dart';
import 'package:project_azkar/widgets/fade_in_asset_image.dart';

Widget _wrapWithRtlApp(Widget home) {
  return MaterialApp(
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: home),
    ),
  );
}

void main() {
  setUp(() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  });

  tearDown(() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  });

  testWidgets('PrayersPage does not precache non-carousel prayer images', (
    tester,
  ) async {
    await tester.pumpWidget(_wrapWithRtlApp(const PrayersPage()));

    final context = tester.element(find.byType(PrayersPage));
    final duhaKey = await tester.runAsync(
      () => const AssetImage(
        AppImages.prayerDuha,
      ).obtainKey(createLocalImageConfiguration(context)),
    );

    await tester.pump(const Duration(seconds: 1));

    final status = PaintingBinding.instance.imageCache.statusForKey(duhaKey!);
    expect(status.keepAlive, isFalse);
    expect(status.pending, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'PrayersGrid and CarouselPrayers push PrayerDetails with allowSnapshotting disabled',
    (tester) async {
      await tester.pumpWidget(_wrapWithRtlApp(const PrayersPage()));

      // 1. From PrayersGrid
      await tester.tap(find.text('صلاة الضحى'));
      await tester.pumpAndSettle();

      final gridDetailsContext = tester.element(find.byType(PrayerDetails));
      final gridRoute = ModalRoute.of(gridDetailsContext);
      expect(gridRoute, isA<MaterialPageRoute<dynamic>>());
      expect((gridRoute! as MaterialPageRoute<dynamic>).allowSnapshotting, isFalse);

      // Pop back to PrayersPage
      Navigator.of(gridDetailsContext).pop();
      await tester.pumpAndSettle();

      // 2. From CarouselPrayers
      final carouselCard = find.descendant(
        of: find.byType(CarouselView),
        matching: find.text('صلاة الوتر'),
      );
      await tester.tap(carouselCard, warnIfMissed: false);
      await tester.pumpAndSettle();

      final carouselDetailsContext = tester.element(find.byType(PrayerDetails));
      final carouselRoute = ModalRoute.of(carouselDetailsContext);
      expect(carouselRoute, isA<MaterialPageRoute<dynamic>>());
      expect(
        (carouselRoute! as MaterialPageRoute<dynamic>).allowSnapshotting,
        isFalse,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PrayerDetails fades in uncached hero image and shows cached hero image synchronously',
    (tester) async {
      final duha = PrayersRepo.getPrayerByType(PrayerCategories.duha);

      // 1. Cold open: uncached image starts at opacity 0.0 inside FadeInAssetImage.
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: PrayerDetails(duha),
          ),
        ),
      );

      final heroImageFinder = find.byType(FadeInAssetImage);
      final heroOpacityFinder = find.descendant(
        of: heroImageFinder,
        matching: find.byType(AnimatedOpacity),
      );
      expect(heroImageFinder, findsOneWidget);
      expect(heroOpacityFinder, findsOneWidget);
      expect(tester.widget<AnimatedOpacity>(heroOpacityFinder).opacity, 0.0);

      // Complete decode and verify scrolling collapses SliverAppBar cleanly.
      final context = tester.element(heroImageFinder);
      await tester.runAsync(
        () => precacheImage(AssetImage(duha.imagePath), context),
      );
      await tester.pump();
      expect(tester.widget<AnimatedOpacity>(heroOpacityFinder).opacity, 1.0);
      await tester.pumpAndSettle();

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 2. Warm reopen: image is now in ImageCache, so no AnimatedOpacity wrapper is built.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: PrayerDetails(duha),
          ),
        ),
      );
      expect(heroOpacityFinder, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
