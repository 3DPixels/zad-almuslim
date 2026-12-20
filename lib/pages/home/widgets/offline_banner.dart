import 'package:material_ui/material_ui.dart';
import 'package:project_azkar/utils/app_colors.dart';
import 'package:project_azkar/widgets/location_picker_sheet.dart';

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      margin: const EdgeInsets.only(bottom: 5),
      color: AppColors.darkPageBG,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Row(
            spacing: 8,
            children: [
              const SizedBox(
                width: 20,
                child: Icon(Icons.warning_amber_rounded, color: Colors.orange),
              ),
              Expanded(
                flex: 9,
                child: Text(
                  "تعذر تحديث الموقع، يتم عرض الموقع المحفوظ.\n اسحب الشاشة لأسفل للمحاولة مجدداً.",
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.orange,
                    height: 1.8,
                  ),
                ),
              ),
              const SizedBox(width: 20),
            ],
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () => LocationPickerSheet.show(context),
            icon: const Icon(Icons.edit_location_alt_outlined, size: 16),
            label: const Text('اختيار الموقع يدوياً'),
          ),
        ],
      ),
    );
  }
}
