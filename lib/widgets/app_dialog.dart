import 'package:material_ui/material_ui.dart';

import '../utils/app_colors.dart';

/// Unified dark-themed dialog matching bottom sheet colors (`AppColors.darkSurface` + `AppColors.darkBorder`).
class AppDialog extends StatelessWidget {
  final IconData? icon;
  final Color iconColor;
  final String title;
  final String? content;
  final Widget? contentWidget;
  final List<Widget> actions;
  final EdgeInsetsGeometry contentPadding;
  final EdgeInsetsGeometry actionsPadding;

  const AppDialog({
    super.key,
    this.icon,
    this.iconColor = AppColors.primary,
    required this.title,
    this.content,
    this.contentWidget,
    required this.actions,
    this.contentPadding = const EdgeInsets.fromLTRB(20, 0, 20, 16),
    this.actionsPadding = const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
      backgroundColor: AppColors.darkSurface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.darkBorder),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      contentPadding: contentPadding,
      actionsPadding: actionsPadding,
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
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content:
          contentWidget ??
          (content != null
              ? Text(
                  content!,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: Colors.white70, height: 1.6),
                )
              : null),
      actionsAlignment: MainAxisAlignment.end,
      actions: [
        // Apply a uniform button text size and wrap the entire Row in a single FittedBox.
        // Wrapping each button individually in Flexible+FittedBox previously kept short labels
        // ("لاحقاً") at 16sp while shrinking longer labels ("تحديد عبر GPS") down to ~11sp.
        Theme(
          data: Theme.of(context).copyWith(
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(
                textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: actions),
          ),
        ),
      ],
    );
  }
}
