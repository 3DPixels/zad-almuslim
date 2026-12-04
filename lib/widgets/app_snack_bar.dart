import 'package:flutter/material.dart';

import '../utils/app_colors.dart';

/// Unified floating SnackBar helper applying consistent theme styling, swipe-to-dismiss,
/// and smooth enter/exit animations across the entire app.
abstract final class AppSnackBar {
  /// Shared enter/exit animation timing and curves for all app SnackBars.
  static const AnimationStyle defaultAnimationStyle = AnimationStyle(
    duration: Duration(milliseconds: 500),
    reverseDuration: Duration(milliseconds: 1050),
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
    final targetMessenger =
        messenger ?? (context != null ? ScaffoldMessenger.of(context) : null);
    if (targetMessenger == null) return;

    targetMessenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: duration,
          backgroundColor: backgroundColor,
          dismissDirection: DismissDirection.startToEnd,
          action: action,
          content: icon != null
              ? Row(
                  spacing: 10,
                  children: [
                    Icon(icon, color: iconColor, size: 20),
                    Expanded(
                      child: Text(
                        message,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                      ),
                    ),
                  ],
                )
              : Text(
                  message,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
        ),
        snackBarAnimationStyle: defaultAnimationStyle,
      );
  }
}
