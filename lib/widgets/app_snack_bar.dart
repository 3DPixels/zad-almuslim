import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../utils/app_colors.dart';

/// Unified floating SnackBar helper applying consistent dark theme styling, swipe-to-dismiss,
/// tinted border/elevation, subtle haptic feedback, and a whole-card shake + shimmer entrance
/// so alerts stand out without departing from the app's dark palette.
abstract final class AppSnackBar {
  /// Shared enter/exit animation timing and curves for all app SnackBars.
  static const AnimationStyle defaultAnimationStyle = AnimationStyle(
    duration: Duration(milliseconds: 400),
    reverseDuration: Duration(milliseconds: 800),
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  /// Displays a styled floating SnackBar using either a pre-captured [messenger]
  /// (safe across async gaps / sheet pops) or `ScaffoldMessenger.of(context)`.
  static void show({
    BuildContext? context,
    ScaffoldMessengerState? messenger,
    required String message,
    IconData? icon,
    Color iconColor = AppColors.primary,
    SnackBarAction? action,
    Duration duration = const Duration(seconds: 2),
    Color? backgroundColor,
  }) {
    final targetMessenger = messenger ?? (context != null ? ScaffoldMessenger.of(context) : null);
    if (targetMessenger == null) return;

    // Tactile nudge so users immediately notice feedback even in peripheral vision.
    HapticFeedback.lightImpact();

    final accentColor = icon != null ? iconColor : AppColors.primary;

    // Build the entire visible card inside `content` while keeping the outer SnackBar
    // transparent/unclipped, so the whole card (border, background, icon, text, action)
    // shakes and shimmers together rather than only shaking the inner text.
    final Widget snackCard = Material(
      color: backgroundColor ?? AppColors.darkSurface,
      elevation: 10,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: accentColor.withValues(alpha: 0.45), width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          spacing: 12,
          children: [
            if (icon != null)
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (action != null)
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: action.textColor ?? AppColors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () {
                  targetMessenger.hideCurrentSnackBar(reason: SnackBarClosedReason.action);
                  action.onPressed();
                },
                child: Text(
                  action.label,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                ),
              ),
          ],
        ),
      ),
    );

    targetMessenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: duration,
          backgroundColor: Colors.transparent,
          elevation: 0,
          padding: EdgeInsets.zero,
          shape: const RoundedRectangleBorder(side: BorderSide.none),
          clipBehavior: Clip.none,
          dismissDirection: DismissDirection.startToEnd,
          content: snackCard
              .animate(delay: const Duration(milliseconds: 180))
              .shake(hz: 6, rotation: 0.025)
              .shimmer(duration: const Duration(milliseconds: 700)),
        ),
        snackBarAnimationStyle: defaultAnimationStyle,
      );
  }
}
