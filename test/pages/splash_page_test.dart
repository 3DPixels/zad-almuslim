import 'package:animations/animations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:project_azkar/pages/splash/splash_page.dart';
import 'package:project_azkar/pages/splash/widgets/zad_logo_painter.dart';
import 'package:project_azkar/utils/app_colors.dart';

class _TrackingCubit extends Cubit<int> {
  final VoidCallback onCreated;

  _TrackingCubit({required this.onCreated}) : super(0) {
    onCreated();
  }
}

class _BoolCubit extends Cubit<bool> {
  _BoolCubit() : super(true);
}

void main() {
  group('SplashPage', () {
    testWidgets(
      'plays full animation on #0E2314, fades through to destination, and prevents going back to splash',
      (tester) async {
        const destinationKey = Key('destination_screen');

        await tester.pumpWidget(
          MaterialApp(
            home: SplashPage(
              duration: const Duration(milliseconds: 1000),
              transitionDuration: const Duration(milliseconds: 600),
              nextPageBuilder: (_) => const Scaffold(
                key: destinationKey,
                body: Center(child: Text('Home')),
              ),
            ),
          ),
        );

        // Frame 0: Splash content is visible on the exact native splash color with ZadLogoPainter.
        expect(find.byKey(const ValueKey<String>('splash_content')), findsOneWidget);
        expect(find.byKey(destinationKey), findsNothing);

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
        expect(scaffold.backgroundColor, AppColors.darkGreenPageBG);

        final logoPaints = tester.widgetList<CustomPaint>(find.byType(CustomPaint));
        expect(logoPaints.any((cp) => cp.painter is ZadLogoPainter), isTrue);
        expect(logoPaints.any((cp) => cp.painter is IslamicHaloPainter), isTrue);

        // Mid-animation: still showing splash content, title & subtitle present, destination not mounted.
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('زاد المسلم'), findsOneWidget);
        expect(find.text('أذكار ومواقيت الصلاة'), findsOneWidget);
        expect(find.byKey(destinationKey), findsNothing);

        // Finish splash choreography + FadeThroughTransition.
        await tester.pump(const Duration(milliseconds: 450));
        expect(find.byType(FadeThroughTransition), findsWidgets);
        await tester.pumpAndSettle();

        expect(find.byKey(destinationKey), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('splash_content')), findsNothing);
        expect(find.text('زاد المسلم'), findsNothing);

        // No splash route exists on the Navigator stack, so Back can never return to splash.
        final destinationContext = tester.element(find.byKey(destinationKey));
        expect(Navigator.of(destinationContext).canPop(), isFalse);
        expect(find.byType(PopScope), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('blocks back navigation during splash animation via PopScope', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: SplashPage(
            duration: const Duration(milliseconds: 1000),
            transitionDuration: const Duration(milliseconds: 400),
            nextPageBuilder: (_) => const Scaffold(body: Text('Done')),
          ),
        ),
      );

      final popScope = tester.widget<PopScope>(find.byType(PopScope));
      expect(popScope.canPop, isFalse);

      // Simulate system Back press mid-splash; splash remains active until animation completes.
      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey<String>('splash_content')), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(find.text('Done'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('splash_content')), findsNothing);
    });

    testWidgets(
      'preserves MyApp cubit init order: eager SettingsCubit inits during splash, lazy PrayerTimesCubit inits on destination mount',
      (tester) async {
        bool eagerInitialized = false;
        bool lazyInitialized = false;

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<_TrackingCubit>(
                create: (_) => _TrackingCubit(onCreated: () => lazyInitialized = true),
              ),
              BlocProvider<Cubit<bool>>(
                lazy: false,
                create: (_) {
                  eagerInitialized = true;
                  return _BoolCubit();
                },
              ),
            ],
            child: MaterialApp(
              home: SplashPage(
                duration: const Duration(milliseconds: 500),
                transitionDuration: const Duration(milliseconds: 300),
                nextPageBuilder: (_) => Builder(
                  builder: (context) {
                    // Simulates HomePage reading PrayerTimesCubit when mounted after splash.
                    context.read<_TrackingCubit>();
                    return const Scaffold(body: Text('MainPage'));
                  },
                ),
              ),
            ),
          ),
        );

        // During splash: eager cubit already initialized, lazy cubit waits for HomePage mount.
        expect(eagerInitialized, isTrue);
        expect(lazyInitialized, isFalse);

        // After splash completes and FadeThroughTransition settles: lazy cubit initializes cleanly.
        await tester.pump(const Duration(milliseconds: 550));
        await tester.pumpAndSettle();

        expect(find.text('MainPage'), findsOneWidget);
        expect(lazyInitialized, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('honors reduced motion accessibility setting and transitions cleanly', (
      tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: SplashPage(
              duration: const Duration(milliseconds: 1600),
              transitionDuration: const Duration(milliseconds: 750),
              nextPageBuilder: (_) => const Scaffold(body: Text('Ready')),
            ),
          ),
        ),
      );

      // Should finish quickly (~280ms) with zero-duration switch instead of waiting 2350ms.
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(find.text('Ready'), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('splash_content')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'keeps rotating the background halo continuously through FadeThroughTransition until unmounted',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: SplashPage(
              duration: const Duration(milliseconds: 800),
              transitionDuration: const Duration(milliseconds: 600),
              nextPageBuilder: (_) => const Scaffold(body: Text('Next')),
            ),
          ),
        );

        double currentHaloRotation() {
          final paint = tester
              .widgetList<CustomPaint>(find.byType(CustomPaint))
              .firstWhere((cp) => cp.painter is IslamicHaloPainter);
          return (paint.painter as IslamicHaloPainter).rotation;
        }

        // Advance right to the end of the splash choreography (FadeThroughTransition begins).
        await tester.pump(const Duration(milliseconds: 800));
        final rotAtTransitionStart = currentHaloRotation();
        expect(rotAtTransitionStart, greaterThan(0.0));

        // Mid-fade-out (still mounted inside PageTransitionSwitcher): halo must keep spinning live.
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byKey(const ValueKey<String>('splash_content')), findsOneWidget);
        final rotMidTransition = currentHaloRotation();
        expect(rotMidTransition, greaterThan(rotAtTransitionStart));

        // Finish FadeThroughTransition; _SplashContent and its spin controller dispose cleanly.
        await tester.pumpAndSettle();
        expect(find.text('Next'), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('splash_content')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
