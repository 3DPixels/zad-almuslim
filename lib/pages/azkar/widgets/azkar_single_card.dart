import 'package:material_ui/material_ui.dart';

import '../../../data/models/dua_model.dart';
import '../../../utils/app_colors.dart';
import '../../../utils/app_fonts.dart';
import '../../../widgets/dua_card_actions.dart';

/// Carousel card displaying a single supplication, metadata, and Copy/Share/status bar.
class AzkarSingleCard extends StatelessWidget {
  final DuaModel supplication;

  /// Whether this zekr is completed (highlights border and displays the `مقروء` badge).
  final bool isCompleted;

  /// 1-based position of this card in the category carousel.
  final int cardNumber;

  /// Total number of cards in the category carousel.
  final int totalCards;

  const AzkarSingleCard({
    super.key,
    required this.supplication,
    required this.isCompleted,
    required this.cardNumber,
    required this.totalCards,
  });

  @override
  Widget build(BuildContext context) {
    final duaStyle = Theme.of(
      context,
    ).textTheme.titleLarge?.copyWith(fontFamily: AppFonts.notoSans, height: 1.7);
    final hasMetadata = supplication.benefit.isNotEmpty || supplication.source.isNotEmpty;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.darkGreenSurface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.primary.withValues(alpha: isCompleted ? 0.45 : 0.15)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: _AutoShrinkText(
                      supplication.dua,
                      style: duaStyle ?? const TextStyle(fontSize: 22, height: 1.7),
                    ),
                  ),
                  if (hasMetadata) ...[
                    const SizedBox(height: 16),
                    Divider(thickness: 1, color: AppColors.primary.withValues(alpha: 0.15)),
                    const SizedBox(height: 12),
                  ],
                  if (supplication.benefit.isNotEmpty)
                    Text(
                      supplication.benefit,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(
                        context,
                      ).textTheme.bodyLarge?.copyWith(color: duaCardIconsColor, height: 1.6),
                    ),
                  if (supplication.source.isNotEmpty)
                    DuaSourceButton(
                      supplication: supplication,
                      color: AppColors.primary,
                      sheetBackgroundColor: AppColors.darkGreenSurface,
                      iconSize: 18,
                    ),
                ],
              ),
            ),
          ),

          // Bottom Toolbar (Copy, Share + Completed Badge / Card Number)
          Container(
            decoration: BoxDecoration(
              color: AppColors.darkGreenNavBarBG,
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
              border: BorderDirectional(
                top: BorderSide(color: AppColors.primary.withValues(alpha: 0.15)),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                DuaCopyShareButtons(supplication: supplication),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Row(
                    spacing: 8,
                    children: [
                      if (isCompleted)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(
                            spacing: 4,
                            children: [
                              Icon(Icons.check_circle_rounded, size: 14, color: AppColors.primary),
                              Text(
                                'مقروء',
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      Text(
                        '$cardNumber / $totalCards',
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: duaCardIconsColor),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bundles all 6 inputs that can change how tall the text wraps.
/// Because Dart records support value equality (`==`), comparing two keys tells us
/// instantly whether we can reuse the cached font size or need to re-measure.
typedef _AutoShrinkCacheKey = ({
  String text,
  TextStyle style,
  double maxWidth,
  double maxHeight,
  TextDirection textDirection,
  TextScaler textScaler,
});

/// Finds the largest font size (down to [_minFontSize]) that fits inside the card's
/// available height without clipping, caches the result, and falls back to scrolling
/// only if the text still overflows at [_minFontSize].
class _AutoShrinkText extends StatefulWidget {
  /// Supplication text to measure and display.
  final String text;

  /// Starting (maximum) text style before any shrinking is applied.
  final TextStyle style;

  const _AutoShrinkText(this.text, {required this.style});

  @override
  State<_AutoShrinkText> createState() => _AutoShrinkTextState();
}

class _AutoShrinkTextState extends State<_AutoShrinkText> {
  /// Smallest readable font size before giving up on shrinking and enabling scrolling.
  static const double _minFontSize = 12.0;

  /// Snapshot of the inputs from the last measurement (null until the first layout).
  _AutoShrinkCacheKey? _cachedKey;

  /// Best font size found for [_cachedKey].
  double _cachedFontSize = 22.0;

  /// True if the text still exceeded `maxHeight` even at [_minFontSize] (needs scrolling).
  bool _cachedOverflows = false;

  /// Computes and caches the fitting font size whenever any input in [key] changes.
  void _measureIfNeeded(_AutoShrinkCacheKey key) {
    // Cache hit: nothing affecting text wrapping changed, so skip all measurement work.
    if (_cachedKey == key) return;

    final baseFontSize = key.style.fontSize ?? 22.0;
    // Never shrink "upward" if the theme's starting font is already smaller than 12.
    final effectiveMin = _minFontSize < baseFontSize ? _minFontSize : baseFontSize;

    double chosenSize = baseFontSize;
    bool stillOverflows = false;

    // Only measure when the parent gave us real, finite box dimensions to fit inside.
    if (key.maxHeight.isFinite && key.maxWidth > 0 && key.maxHeight > 0) {
      // Reuse ONE TextPainter across all binary-search probes instead of creating ~6 of them.
      final painter = TextPainter(
        textAlign: TextAlign.center,
        textDirection: key.textDirection,
        textScaler: key.textScaler,
      );

      // Returns true if the text wraps within `maxHeight` at the candidate `fontSize`.
      bool fits(double fontSize) {
        painter
          // Give the engine the text + candidate font size to shape and wrap.
          ..text = TextSpan(
            text: key.text,
            style: key.style.copyWith(fontSize: fontSize),
          )
          // Ask Flutter's text engine to wrap lines inside `maxWidth` so `painter.height` updates.
          ..layout(maxWidth: key.maxWidth);
        return painter.height <= key.maxHeight;
      }

      try {
        // Fast path: if the full baseFontSize already fits, no binary search needed!
        if (!fits(baseFontSize)) {
          if (!fits(effectiveMin)) {
            // Even the smallest allowed font is too tall -> keep min size and turn on scrolling.
            chosenSize = effectiveMin;
            stillOverflows = true;
          } else {
            // Binary search between `effectiveMin` (fits) and `baseFontSize` (too tall)
            // until the gap is <= 0.5px (~5 probes instead of ~20).
            double low = effectiveMin;
            double high = baseFontSize;
            while ((high - low) > 0.5) {
              final mid = (low + high) / 2;
              if (fits(mid)) {
                low = mid; // `mid` fits, so try slightly larger sizes.
              } else {
                high = mid; // `mid` overflows, so try smaller sizes.
              }
            }
            chosenSize = low;
          }
        }
      } finally {
        // Always release the native Skia/Impeller paragraph object allocated by TextPainter.
        painter.dispose();
      }
    }

    // Save inputs + results so future rebuilds with the same bounds are instant.
    _cachedKey = key;
    _cachedFontSize = chosenSize;
    _cachedOverflows = stillOverflows;
  }

  @override
  Widget build(BuildContext context) {
    // Read RTL/LTR direction and the user's OS Accessibility font-size multiplier.
    final textDirection = Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);

    // LayoutBuilder tells us the exact pixel box (maxWidth, maxHeight) available inside this card.
    return LayoutBuilder(
      builder: (context, constraints) {
        _measureIfNeeded((
          text: widget.text,
          style: widget.style,
          maxWidth: constraints.maxWidth,
          maxHeight: constraints.maxHeight,
          textDirection: textDirection,
          textScaler: textScaler,
        ));

        final textWidget = Text(
          widget.text,
          textAlign: TextAlign.center,
          style: widget.style.copyWith(fontSize: _cachedFontSize),
        );

        return _cachedOverflows ? SingleChildScrollView(child: textWidget) : textWidget;
      },
    );
  }
}
