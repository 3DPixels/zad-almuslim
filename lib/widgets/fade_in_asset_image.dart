import 'package:material_ui/material_ui.dart';

class FadeInAssetImage extends StatelessWidget {
  final String assetPath;
  final BoxFit fit;
  final int? cacheWidth;
  final Duration fadeDuration;
  final Curve fadeCurve;

  const FadeInAssetImage({
    super.key,
    required this.assetPath,
    this.fit = BoxFit.cover,
    this.cacheWidth,
    this.fadeDuration = const Duration(milliseconds: 350),
    this.fadeCurve = Curves.easeOut,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      assetPath,
      fit: fit,
      cacheWidth: cacheWidth, // Optional: null decodes at the asset's native size
      gaplessPlayback:
          true, // Keeps the previous frame painted if the widget/asset updates instead of flashing blank
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        return AnimatedOpacity(
          opacity: frame == null ? 0.0 : 1.0,
          duration: fadeDuration,
          curve: fadeCurve,
          child: child,
        );
      },
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
  }
}
