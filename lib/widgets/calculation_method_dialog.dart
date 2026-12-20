import 'package:adhan/adhan.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../pages/home/cubits/prayer_times_cubit.dart';
import '../pages/settings/cubits/settings_cubit.dart';
import '../services/adhan_service.dart';
import '../utils/app_colors.dart';
import 'app_dialog.dart';

class CalculationMethodDialog extends StatelessWidget {
  const CalculationMethodDialog({super.key});

  /// Opens the prayer calculation method selector dialog.
  static Future<void> show(BuildContext context) {
    return showDialog<void>(context: context, builder: (_) => const CalculationMethodDialog());
  }

  @override
  Widget build(BuildContext context) {
    final selectedMethod = context.select(
      (SettingsCubit cubit) => cubit.state.selectedCalculationMethod,
    );
    final location = context.read<PrayerTimesCubit>().state.location;
    final autoLabel = location != null
        ? 'تلقائي (${AdhanService.getCalcMethodName(AdhanService.getAutoMethodForCountry(location.countryCode))})'
        : 'تلقائي (حسب الموقع)';

    return AppDialog(
      icon: Icons.tune_rounded,
      title: 'طريقة الحساب',
      contentPadding: const EdgeInsets.only(top: 4, bottom: 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      contentWidget: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: RadioGroup<CalculationMethod?>(
            groupValue: selectedMethod,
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
                const Divider(color: AppColors.darkBorder, height: 1),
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
  }
}
