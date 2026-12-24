import 'dart:math' as math;

import 'package:animations/animations.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:project_azkar/pages/main_page.dart';
import 'package:project_azkar/utils/app_colors.dart';
import 'package:project_azkar/utils/app_fonts.dart';

import 'widgets/zad_logo_painter.dart';

/// Animated splash gate that seamlessly takes over from the native Android splash (`#0E2314` +
/// centered `288dp` vector **زاد** mark), plays a calm calligraphic light-sweep and title reveal,
/// and transitions into [MainPage] via Material's [FadeThroughTransition].
///
/// Using [PageTransitionSwitcher] instead of `Navigator.pushReplacement` avoids Android's default
/// `MaterialPageRoute` bitmap snapshotting (which would freeze the spinning halo during exit),
/// keeps `MainPage` unmounted until transition begins (so no location/permission dialogs interrupt
/// the splash), and leaves zero splash route on the Navigator stack so Back can never return here.
class SplashPage extends StatefulWidget {
  /// Destination widget builder shown once the animation completes. Defaults to [MainPage].
  final WidgetBuilder? nextPageBuilder;

  /// Duration of the splash choreography before beginning the fade-through transition.
  final Duration duration;

  /// Duration of the [FadeThroughTransition] (first 30% fades splash out while halo keeps spinning;
  /// remaining 70% smoothly fades and scales the destination in).
  final Duration transitionDuration;

  const SplashPage({
    super.key,
    this.nextPageBuilder,
    this.duration = const Duration(milliseconds: 2100),
    this.transitionDuration = const Duration(milliseconds: 750),
  });

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  bool _showDestination = false;

  void _handleSplashComplete() {
    if (!mounted || _showDestination) return;
    setState(() => _showDestination = true);
  }

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);
    final WidgetBuilder destinationBuilder = widget.nextPageBuilder ?? (_) => const MainPage();

    return PageTransitionSwitcher(
      duration: reduceMotion ? Duration.zero : widget.transitionDuration,
      layoutBuilder: (entries) => Stack(fit: StackFit.expand, children: entries),
      transitionBuilder: (child, primaryAnimation, secondaryAnimation) {
        return FadeThroughTransition(
          animation: primaryAnimation,
          secondaryAnimation: secondaryAnimation,
          fillColor: AppColors.darkGreenPageBG,
          child: child,
        );
      },
      child: _showDestination
          ? KeyedSubtree(
              key: const ValueKey<String>('splash_destination'),
              child: destinationBuilder(context),
            )
          : _SplashContent(
              key: const ValueKey<String>('splash_content'),
              duration: widget.duration,
              onCompleted: _handleSplashComplete,
            ),
    );
  }
}

class _SplashContent extends StatefulWidget {
  final Duration duration;
  final VoidCallback onCompleted;

  const _SplashContent({super.key, required this.duration, required this.onCompleted});

  @override
  State<_SplashContent> createState() => _SplashContentState();
}

class _SplashContentState extends State<_SplashContent> with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _spinController;
  late final Listenable _mergedAnimation;

  late final Animation<double> _haloOpacity;
  late final Animation<double> _haloScale;
  late final Animation<double> _logoLift;
  late final Animation<double> _logoScale;
  late final Animation<double> _shimmerProgress;
  late final Animation<double> _dotGlow;
  late final Animation<double> _titleOpacity;
  late final Animation<double> _titleSlide;
  late final Animation<double> _dividerFactor;
  late final Animation<double> _subtitleOpacity;

  bool _hasStarted = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(vsync: this, duration: widget.duration);
    // Dedicated continuous rotation controller: stays live through the hold AND throughout the
    // outgoing FadeThroughTransition until PageTransitionSwitcher disposes _SplashContent.
    _spinController = AnimationController(vsync: this, duration: const Duration(seconds: 10));
    _mergedAnimation = Listenable.merge([_controller, _spinController]);

    // Subtle Islamic geometric halo + emerald aura bloom behind the mark.
    _haloOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.05, 0.42, curve: Curves.easeOut),
    );
    _haloScale = Tween<double>(begin: 0.78, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.05, 0.50, curve: Curves.easeOutCubic),
      ),
    );

    // Starts at 0 offset & 1.0 scale on frame 0 to match the native Android splash pixel-for-pixel,
    // then gently breathes and glides upward to make balanced room for the title.
    _logoLift = Tween<double>(begin: 0.0, end: -38.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.10, 0.50, curve: Curves.easeOutCubic),
      ),
    );
    _logoScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.06).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.06, end: 1.0).chain(CurveTween(curve: Curves.easeInOutSine)),
        weight: 55,
      ),
    ]).animate(CurvedAnimation(parent: _controller, curve: const Interval(0.08, 0.54)));

    // Diagonal jewel light sweep across the calligraphic strokes.
    _shimmerProgress = Tween<double>(begin: -0.35, end: 1.35).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.22, 0.72, curve: Curves.easeInOutCubic),
      ),
    );

    // Soft celebratory glow pulse around the dot above Zaa.
    _dotGlow = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeOut)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.35).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 55,
      ),
    ]).animate(CurvedAnimation(parent: _controller, curve: const Interval(0.28, 0.80)));

    // App title ("زاد المسلم"), expanding emerald accent line, and subtitle reveal.
    _titleOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.34, 0.68, curve: Curves.easeOut),
    );
    _titleSlide = Tween<double>(begin: 18.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.34, 0.68, curve: Curves.easeOutCubic),
      ),
    );
    _dividerFactor = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.44, 0.74, curve: Curves.easeOutCubic),
    );
    _subtitleOpacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.50, 0.80, curve: Curves.easeOut),
    );

    _controller.addStatusListener(_onAnimationStatusChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasStarted) return;
    _hasStarted = true;

    // Honor OS "Remove animations" accessibility setting with a quick minimal handoff.
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.duration = const Duration(milliseconds: 280);
    } else {
      _spinController.repeat();
    }
    _controller.forward();
  }

  void _onAnimationStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      widget.onCompleted();
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_onAnimationStatusChanged);
    _controller.dispose();
    _spinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.disableAnimationsOf(context);

    // PopScope(canPop: false) prevents hardware/gesture Back presses while splash is visible,
    // and automatically unmounts once PageTransitionSwitcher disposes _SplashContent.
    return PopScope(
      canPop: false,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarColor: AppColors.darkGreenPageBG,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: Scaffold(
          backgroundColor: AppColors.darkGreenPageBG,
          body: AnimatedBuilder(
            animation: _mergedAnimation,
            builder: (context, _) {
              final double lift = reduceMotion ? -28.0 : _logoLift.value;
              final double scale = reduceMotion ? 1.0 : _logoScale.value;
              final double haloRotation = reduceMotion ? 0.0 : _spinController.value * 2 * math.pi;

              return Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Continuously rotating Islamic geometric halo + emerald aura behind logo.
                  Center(
                    child: Transform.translate(
                      offset: Offset(0, lift),
                      child: Transform.scale(
                        scale: reduceMotion ? 1.0 : _haloScale.value,
                        child: CustomPaint(
                          size: const Size(290, 290),
                          painter: IslamicHaloPainter(
                            opacity: _haloOpacity.value,
                            rotation: haloRotation,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 2. Centered 288dp vector Zad logo (matches native splash_icon.xml on frame 0).
                  Center(
                    child: Transform.translate(
                      offset: Offset(0, lift),
                      child: Transform.scale(
                        scale: scale,
                        child: CustomPaint(
                          size: const Size(288, 288),
                          painter: ZadLogoPainter(
                            shimmerProgress: reduceMotion ? -1.0 : _shimmerProgress.value,
                            dotGlow: reduceMotion ? 0.25 : _dotGlow.value,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // 3. Brand title + glowing emerald accent bar + subtitle beneath the lifted logo.
                  Center(
                    child: Transform.translate(
                      offset: const Offset(0, 96),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Opacity(
                              opacity: _titleOpacity.value,
                              child: Transform.translate(
                                offset: Offset(0, reduceMotion ? 0.0 : _titleSlide.value),
                                child: const Text(
                                  'زاد المسلم',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: AppFonts.amiri,
                                    fontSize: 34,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    height: 1.25,
                                    shadows: [Shadow(color: Color(0x400FD851), blurRadius: 16)],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Opacity(
                              opacity: _dividerFactor.value,
                              child: Container(
                                width: 76 * _dividerFactor.value,
                                height: 2.2,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(2),
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0x000FD851),
                                      AppColors.primary,
                                      Color(0xFFA8FF6E),
                                      AppColors.primary,
                                      Color(0x000FD851),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Opacity(
                              opacity: _subtitleOpacity.value,
                              child: const Text(
                                'أذكار ومواقيت الصلاة',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: AppFonts.ibmPlex,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white70,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
