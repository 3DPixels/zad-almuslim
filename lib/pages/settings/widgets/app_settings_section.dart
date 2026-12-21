import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/user_location.dart';
import '../../../extensions/date_time_extensions.dart';
import '../../../services/adhan_service.dart';
import '../../../utils/app_colors.dart';
import '../../../widgets/calculation_method_dialog.dart';
import '../../../widgets/hijri_offset_dialog.dart';
import '../../../widgets/location_picker_sheet.dart';
import '../../home/cubits/prayer_times_cubit.dart';
import '../cubits/settings_cubit.dart';
import '../notification_settings_page.dart';
import 'settings_section_card.dart';

/// Primary settings section linking to [NotificationSettingsPage] and controlling
/// location, calculation method, and Hijri calendar offset.
class AppSettingsSection extends StatelessWidget {
  const AppSettingsSection({super.key});

  String _notificationsSubtitle(SettingsState state) {
    final prayers = state.prayerNotifications;
    final azkar = state.morningNightAzkarNotifications;
    if (prayers && azkar) {
      return 'الصلاة والأذكار • ${state.notificationBehaviour.label}';
    }
    if (prayers) {
      return 'إشعارات الصلاة • ${state.notificationBehaviour.label}';
    }
    if (azkar) {
      return 'أذكار الصباح والمساء';
    }
    return 'متوقفة';
  }

  String _calculationSubtitle(SettingsState settingsState, UserLocation? location) {
    if (settingsState.selectedCalculationMethod != null) {
      return AdhanService.getCalcMethodName(settingsState.selectedCalculationMethod!);
    }
    if (location == null) return 'تلقائي';

    final autoMethod = AdhanService.getAutoMethodForCountry(location.countryCode);
    return 'تلقائي (${AdhanService.getCalcMethodName(autoMethod)})';
  }

  String _hijriOffsetLabel(int offset) {
    return switch (offset) {
      -2 => '-٢ يوم',
      -1 => '-١ يوم',
      1 => '+١ يوم',
      2 => '+٢ يوم',
      _ => 'تلقائي',
    };
  }

  @override
  Widget build(BuildContext context) {
    final settingsState = context.watch<SettingsCubit>().state;
    final (:location, :locationStatus) = context.select(
      (PrayerTimesCubit c) =>
          (location: c.state.location, locationStatus: c.state.locationStatus),
    );
    final isFetchingLocation = locationStatus == LocationStatus.loading;
    final isBusy = settingsState.isBusy;

    return SettingsSectionCard(
      isBusy: isBusy,
      children: [
        // Dedicated Notification Settings entry point
        ListTile(
          enabled: !isBusy,
          title: const Text('الإشعارات', style: TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(
            _notificationsSubtitle(settingsState),
            style: const TextStyle(fontSize: 12, color: AppColors.hint),
          ),
          trailing: const Icon(Icons.arrow_forward_ios, color: AppColors.hint, size: 16),
          onTap: isBusy
              ? null
              : () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const NotificationSettingsPage()),
                ),
        ),
        // Location Picker (locked while busy rescheduling; shows live GPS progress while fetching)
        ListTile(
          enabled: !isBusy,
          title: const Text('الموقع', style: TextStyle(fontWeight: FontWeight.w600)),
          subtitle: isFetchingLocation
              ? const Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    ),
                    Text(
                      'جاري تحديد الموقع...',
                      style: TextStyle(fontSize: 12, color: AppColors.primary),
                    ),
                  ],
                )
              : Text(
                  location == null
                      ? 'لم يتم تحديد الموقع'
                      : '${location.city}، ${location.country} (${location.source == LocationSource.manual ? 'يدوي' : 'GPS'})',
                  style: const TextStyle(fontSize: 12, color: AppColors.hint),
                ),
          trailing: const Icon(Icons.arrow_forward_ios, color: AppColors.hint, size: 16),
          onTap: isBusy ? null : () => LocationPickerSheet.show(context),
        ),
        // Calculation Method (locked while busy rescheduling alarms)
        ListTile(
          enabled: !isBusy,
          title: const Text('طريقة الحساب', style: TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(
            _calculationSubtitle(settingsState, location),
            style: const TextStyle(fontSize: 12, color: AppColors.hint),
          ),
          trailing: const Icon(Icons.arrow_forward_ios, color: AppColors.hint, size: 16),
          onTap: isBusy ? null : () => CalculationMethodDialog.show(context),
        ),
        // Hijri Offset (locked while busy rescheduling alarms)
        ListTile(
          enabled: !isBusy,
          title: const Text(
            'تعديل التاريخ الهجري',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            '${DateTime.now().toHijriString(offsetDays: settingsState.hijriOffset)} (${_hijriOffsetLabel(settingsState.hijriOffset)})',
            style: const TextStyle(fontSize: 12, color: AppColors.hint),
          ),
          trailing: const Icon(Icons.arrow_forward_ios, color: AppColors.hint, size: 16),
          onTap: isBusy ? null : () => HijriOffsetDialog.show(context),
        ),
      ],
    );
  }
}
