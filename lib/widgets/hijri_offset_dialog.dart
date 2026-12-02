import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../extensions/date_time_extensions.dart';
import '../pages/home/cubits/prayer_times_cubit.dart';
import '../pages/settings/cubits/settings_cubit.dart';
import '../utils/app_colors.dart';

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
    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, settingsState) {
        final location = context.read<PrayerTimesCubit>().state.location;
        final now = DateTime.now();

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
          contentPadding: const EdgeInsets.only(top: 4, bottom: 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          title: Row(
            spacing: 12,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.calendar_month_outlined,
                  color: AppColors.primary,
                  size: 22,
                ),
              ),
              Expanded(
                child: Text(
                  'تعديل التاريخ الهجري',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: RadioGroup<int>(
                groupValue: settingsState.hijriOffset,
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
      },
    );
  }
}
