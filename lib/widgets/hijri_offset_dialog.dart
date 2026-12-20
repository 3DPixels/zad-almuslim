import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../extensions/date_time_extensions.dart';
import '../pages/home/cubits/prayer_times_cubit.dart';
import '../pages/settings/cubits/settings_cubit.dart';
import '../utils/app_colors.dart';
import 'app_dialog.dart';

class HijriOffsetDialog extends StatelessWidget {
  const HijriOffsetDialog({super.key});

  static const List<int> _offsets = [-2, -1, 0, 1, 2];

  static String _labelForOffset(int offset) {
    return switch (offset) {
      -2 => 'تأخير يومين (-٢)',
      -1 => 'تأخير يوم (-١)',
      0 => 'تلقائي (بدون تعديل)',
      1 => 'تقديم يوم (+١)',
      2 => 'تقديم يومين (+٢)',
      _ => 'تلقائي (بدون تعديل)',
    };
  }

  /// Opens the Hijri date offset selector dialog.
  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const HijriOffsetDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hijriOffset = context.select((SettingsCubit cubit) => cubit.state.hijriOffset);
    final location = context.read<PrayerTimesCubit>().state.location;
    final now = DateTime.now();

    return AppDialog(
      icon: Icons.calendar_month_outlined,
      title: 'تعديل التاريخ الهجري',
      contentPadding: const EdgeInsets.only(top: 4, bottom: 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      contentWidget: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: RadioGroup<int>(
            groupValue: hijriOffset,
            onChanged: (int? value) {
              if (value == null) return;
              context.read<SettingsCubit>().updateHijriOffset(
                value,
                location: location,
              );
              Navigator.pop(context);
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: _offsets.map((offset) {
                return RadioListTile<int>(
                  activeColor: AppColors.primary,
                  title: Text(
                    _labelForOffset(offset),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    now.toHijriString(offsetDays: offset),
                    style: const TextStyle(
                      color: AppColors.hint,
                      fontSize: 12,
                    ),
                  ),
                  value: offset,
                );
              }).toList(),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(
            'إلغاء',
            style: TextStyle(color: AppColors.hint),
          ),
        ),
      ],
    );
  }
}
