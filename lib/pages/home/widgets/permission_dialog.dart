import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';

import '../../../utils/app_colors.dart';
import '../../../widgets/app_dialog.dart';
import '../../../widgets/location_picker_sheet.dart';

class PermissionDialog extends StatelessWidget {
  final String title;
  final String content;
  final bool isPermanent;
  final bool isServiceDisabled;
  final VoidCallback? onSelectManually;

  const PermissionDialog({
    super.key,
    required this.title,
    required this.content,
    this.isPermanent = false,
    this.isServiceDisabled = false,
    this.onSelectManually,
  });

  /// Static helper to easily trigger the dialog from anywhere
  static Future<void> show(
    BuildContext context, {
    required String title,
    required String content,
    bool isPermanent = false,
    bool isServiceDisabled = false,
  }) {
    return showDialog(
      context: context,
      builder: (dialogContext) => PermissionDialog(
        title: title,
        content: content,
        isPermanent: isPermanent,
        isServiceDisabled: isServiceDisabled,
        onSelectManually: () {
          Navigator.of(dialogContext).pop();
          if (context.mounted) {
            LocationPickerSheet.show(context);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      icon: isServiceDisabled
          ? Icons.location_disabled_rounded
          : Icons.location_off_rounded,
      iconColor: Colors.orange,
      title: title,
      content: content,
      actions: [
        TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء', style: TextStyle(color: AppColors.hint)),
        ),
        if (onSelectManually != null)
          TextButton.icon(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: onSelectManually,
            icon: const Icon(
              Icons.edit_location_alt_outlined,
              size: 16,
              color: AppColors.primary,
            ),
            label: const Text(
              'اختيار يدوياً',
              style: TextStyle(color: AppColors.primary),
            ),
          ),
        if (isServiceDisabled)
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () {
              Geolocator.openLocationSettings();
              Navigator.of(context).pop();
            },
            child: const Text('تفعيل الموقع'),
          )
        else if (isPermanent)
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () {
              Geolocator.openAppSettings();
              Navigator.of(context).pop();
            },
            child: const Text('الإعدادات'),
          ),
      ],
    );
  }
}
