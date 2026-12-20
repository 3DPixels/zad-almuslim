import 'package:material_ui/material_ui.dart';

import '../../../utils/app_colors.dart';

/// Rounded dark surface card shared across Settings sections with automatic item dividers
/// and an optional top progress indicator when [isBusy] is true.
class SettingsSectionCard extends StatelessWidget {
  final List<Widget> children;

  /// Shows a thin top progress bar while startup hydration or notification scheduling runs.
  final bool isBusy;

  const SettingsSectionCard({
    super.key,
    required this.children,
    this.isBusy = false,
  });

  @override
  Widget build(BuildContext context) {
    final List<Widget> spacedChildren = [];
    for (int i = 0; i < children.length; i++) {
      if (i > 0) {
        spacedChildren.add(const Divider(color: AppColors.darkBorder, height: 1));
      }
      spacedChildren.add(children[i]);
    }

    return Material(
      color: AppColors.darkSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.darkBorder),
      ),
      clipBehavior: Clip.antiAlias, // So splash and top progress bar stay clipped inside corners.
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isBusy)
            const LinearProgressIndicator(
              minHeight: 2,
              color: AppColors.primary,
              backgroundColor: Colors.transparent,
            ),
          ...spacedChildren,
        ],
      ),
    );
  }
}
