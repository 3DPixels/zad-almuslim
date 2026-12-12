import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/user_location.dart';
import '../../../extensions/date_time_extensions.dart';
import '../../../services/adhan_service.dart';
import '../../../utils/app_colors.dart';
import '../../../widgets/app_snack_bar.dart';
import '../../../widgets/calculation_method_dialog.dart';
import '../../../widgets/hijri_offset_dialog.dart';
import '../../../widgets/location_picker_sheet.dart';
import '../../home/cubits/prayer_times_cubit.dart';
import '../cubits/settings_cubit.dart';
import 'prayer_sound_dialog.dart';
import 'settings_dialogs.dart';
import 'settings_section_card.dart';

/// Primary settings section controlling prayer/Azkar notifications, notification sound,
/// OEM delivery troubleshooting, location, calculation method, and Hijri calendar offset.
class AppSettingsSection extends StatelessWidget {
  const AppSettingsSection({super.key});

  Future<void> _handleNotificationToggle(
    BuildContext context, {
    required bool value,
    required UserLocation? location,
    required bool isPrayer,
  }) async {
    if (value && location == null) {
      await SettingsDialogs.showLocationRequired(context);
      return;
    }

    final cubit = context.read<SettingsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final result = isPrayer
        ? await cubit.togglePrayerNotifications(value, location: location)
        : await cubit.toggleMorningNightAzkar(value, location: location);

    if (result == NotificationToggleResult.permissionDenied && context.mounted) {
      await SettingsDialogs.showNotificationPermissionRequired(context);
    } else if (result == NotificationToggleResult.error) {
      AppSnackBar.show(
        messenger: messenger,
        message: 'تعذر جدولة الإشعارات، يرجى المحاولة مرة أخرى',
        icon: Icons.error_outline_rounded,
        iconColor: Colors.orange,
      );
    }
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
    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, settingsState) {
        final (:location, :locationStatus) = context.select(
          (PrayerTimesCubit c) =>
              (location: c.state.location, locationStatus: c.state.locationStatus),
        );
        final isFetchingLocation = locationStatus == LocationStatus.loading;
        final hasActiveNotifications =
            settingsState.prayerNotifications || settingsState.morningNightAzkarNotifications;

        return SettingsSectionCard(
          isBusy: settingsState.isBusy,
          children: [
            // Prayer Notifications (locked while `_init` or toggle scheduling runs)
            SwitchListTile.adaptive(
              activeThumbColor: Colors.white,
              activeTrackColor: AppColors.secondary,
              inactiveTrackColor: AppColors.darkPageBG,
              title: const Text(
                'تفعيل إشعارات الصلاة',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              value: settingsState.prayerNotifications,
              onChanged: settingsState.isBusy
                  ? null
                  : (val) => _handleNotificationToggle(
                      context,
                      value: val,
                      location: location,
                      isPrayer: true,
                    ),
            ),
            // Prayer Notification Sound Dialog
            ListTile(
              title: const Text(
                'صوت إشعارات الصلاة',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                settingsState.prayerNotificationSound.label,
                style: const TextStyle(fontSize: 12, color: AppColors.hint),
              ),
              trailing: const Icon(Icons.arrow_forward_ios, color: AppColors.hint, size: 16),
              onTap: () => PrayerSoundDialog.show(context),
            ),
            // Morning & Night Azkar Notifications
            SwitchListTile(
              activeThumbColor: Colors.white,
              activeTrackColor: AppColors.secondary,
              inactiveTrackColor: AppColors.darkPageBG,
              title: const Text(
                'أذكار الصباح والمساء',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: const Text(
                'بعد الفجر والعصر بـ ١٠ دقائق',
                style: TextStyle(fontSize: 12, color: AppColors.hint),
              ),
              value: settingsState.morningNightAzkarNotifications,
              onChanged: settingsState.isBusy
                  ? null
                  : (val) => _handleNotificationToggle(
                      context,
                      value: val,
                      location: location,
                      isPrayer: false,
                    ),
            ),
            // Quiet OEM guidance & test notification entry point, shown only when notifications are ON.
            if (hasActiveNotifications)
              ListTile(
                // Force LTR so Material's `?` icon (which sets matchTextDirection: true) is not mirrored in RTL.
                leading: const Icon(
                  Icons.help_outline_rounded,
                  color: Colors.orange,
                  size: 22,
                  textDirection: TextDirection.ltr,
                ),
                title: const Text(
                  'لا تصلك الإشعارات؟',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: const Text(
                  'حل مشاكل التأخير واختبار الإشعارات',
                  style: TextStyle(fontSize: 12, color: AppColors.hint),
                ),
                trailing: const Icon(Icons.arrow_forward_ios, color: AppColors.hint, size: 16),
                onTap: () => SettingsDialogs.showNotificationTroubleshooting(context),
              ),
            // Location Picker (shows live GPS progress while LocationStatus.loading is active)
            ListTile(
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
              onTap: () => LocationPickerSheet.show(context),
            ),
            // Calculation Method
            ListTile(
              title: const Text('طريقة الحساب', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                _calculationSubtitle(settingsState, location),
                style: const TextStyle(fontSize: 12, color: AppColors.hint),
              ),
              trailing: const Icon(Icons.arrow_forward_ios, color: AppColors.hint, size: 16),
              onTap: () => CalculationMethodDialog.show(context),
            ),
            // Hijri Offset
            ListTile(
              title: const Text(
                'تعديل التاريخ الهجري',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '${DateTime.now().toHijriString(offsetDays: settingsState.hijriOffset)} (${_hijriOffsetLabel(settingsState.hijriOffset)})',
                style: const TextStyle(fontSize: 12, color: AppColors.hint),
              ),
              trailing: const Icon(Icons.arrow_forward_ios, color: AppColors.hint, size: 16),
              onTap: () => HijriOffsetDialog.show(context),
            ),
          ],
        );
      },
    );
  }
}
