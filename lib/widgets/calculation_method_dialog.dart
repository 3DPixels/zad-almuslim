import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../pages/home/cubits/prayer_times_cubit.dart';
import '../pages/settings/cubits/settings_cubit.dart';
import '../services/adhan_service.dart';
import '../utils/app_colors.dart';

class CalculationMethodDialog extends StatelessWidget {
  const CalculationMethodDialog({super.key});

  /// Opens the prayer calculation method selector dialog.
  static Future<void> show(BuildContext context) {
    return showDialog<void>(context: context, builder: (_) => const CalculationMethodDialog());
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, settingsState) {
        final location = context.read<PrayerTimesCubit>().state.location;
        final autoLabel = location != null
            ? 'تلقائي (${AdhanService.getCalcMethodName(AdhanService.getAutoMethodForCountry(location.countryCode))})'
            : 'تلقائي (حسب الموقع)';

        return AlertDialog(
          backgroundColor: AppColors.darkGreenSurface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: AppColors.darkGreenBorder.withValues(alpha: 0.35)),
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
                child: const Icon(Icons.tune_rounded, color: AppColors.primary, size: 22),
              ),
              Expanded(
                child: Text(
                  'طريقة الحساب',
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
              child: RadioGroup<CalculationMethod?>(
                groupValue: settingsState.selectedCalculationMethod,
                onChanged: (CalculationMethod? value) {
                  context.read<SettingsCubit>().updateCalculationMethod(value, location: location);
                  Navigator.pop(context);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RadioListTile<CalculationMethod?>(
                      activeColor: AppColors.primary,
                      title: Text(
                        autoLabel,
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                      ),
                      value: null,
                    ),
                    const Divider(color: Colors.white12, height: 1),
                    ...CalculationMethod.values
                        .where((method) => method != CalculationMethod.other)
                        .map((method) {
                          return RadioListTile<CalculationMethod?>(
                            activeColor: AppColors.primary,
                            title: Text(
                              AdhanService.getCalcMethodName(method),
                              style: const TextStyle(color: Colors.white, fontSize: 14),
                            ),
                            value: method,
                          );
                        }),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء', style: TextStyle(color: AppColors.hint)),
            ),
          ],
        );
      },
    );
  }
}
