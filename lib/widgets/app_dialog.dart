import 'package:flutter/material.dart';

import '../utils/app_colors.dart';

/// Unified dark-green styled dialog used across the app for consistent UX.
class AppDialog extends StatelessWidget {
  final IconData? icon;
  final Color iconColor;
  final String title;
  final String? content;
  final Widget? contentWidget;
  final List<Widget> actions;

  const AppDialog({
    super.key,
    this.icon,
    this.iconColor = AppColors.primary,
    required this.title,
    this.content,
    this.contentWidget,
    required this.actions,
  });

  static Future<T?> show<T>(
    BuildContext context, {
    IconData? icon,
    Color iconColor = AppColors.primary,
    required String title,
    String? content,
    Widget? contentWidget,
    required List<Widget> actions,
    bool barrierDismissible = true,
  }) {
    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (_) => AppDialog(
        icon: icon,
        iconColor: iconColor,
        title: title,
        content: content,
        contentWidget: contentWidget,
        actions: actions,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.darkGreenSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: AppColors.darkGreenBorder.withValues(alpha: 0.35),
        ),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      title: Row(
        spacing: 12,
        children: [
          if (icon != null)
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content:
          contentWidget ??
          (content != null
              ? Text(
                  content!,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white70,
                    height: 1.6,
                  ),
                )
              : null),
      actions: actions,
    );
  }
}
