import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:project_azkar/utils/app_images.dart';
import 'package:project_azkar/widgets/fade_in_asset_image.dart';

void main() {
  setUp(() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  });

  tearDown(() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
  });

  group('FadeInAssetImage', () {
    testWidgets('fades in via AnimatedOpacity on cold asynchronous load', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: FadeInAssetImage(
              assetPath: AppImages.prayerDuha,
              fadeDuration: Duration(milliseconds: 300),
            ),
          ),
        ),
      );

      final opacityFinder = find.descendant(
        of: find.byType(FadeInAssetImage),
        matching: find.byType(AnimatedOpacity),
      );
      expect(opacityFinder, findsOneWidget);
      expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, 0.0);

      // Await the shared in-flight decode so frame 0 arrives.
      final context = tester.element(find.byType(FadeInAssetImage));
      await tester.runAsync(
        () => precacheImage(const AssetImage(AppImages.prayerDuha), context),
      );
      await tester.pump();

      expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, 1.0);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'renders synchronously without AnimatedOpacity when already cached',
      (tester) async {
        late BuildContext capturedContext;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                capturedContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        await tester.runAsync(
          () => precacheImage(
            const AssetImage(AppImages.prayerDuha),
            capturedContext,
          ),
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: FadeInAssetImage(assetPath: AppImages.prayerDuha),
            ),
          ),
        );

        final opacityFinder = find.descendant(
          of: find.byType(FadeInAssetImage),
          matching: find.byType(AnimatedOpacity),
        );
        expect(opacityFinder, findsNothing);

        final rawImage = tester.widget<RawImage>(find.byType(RawImage));
        expect(rawImage.image, isNotNull);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
