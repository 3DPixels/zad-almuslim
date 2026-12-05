import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:project_azkar/data/models/user_location.dart';
import 'package:project_azkar/extensions/date_time_extensions.dart';
import 'package:project_azkar/pages/settings/changelog_sheet.dart';
import 'package:project_azkar/pages/settings/developer_portfolio_page.dart';
import 'package:project_azkar/utils/app_colors.dart';
import 'package:project_azkar/widgets/app_dialog.dart';
import 'package:project_azkar/widgets/calculation_method_dialog.dart';
import 'package:project_azkar/widgets/hijri_offset_dialog.dart';
import 'package:project_azkar/widgets/location_picker_sheet.dart';
import 'package:project_azkar/widgets/prayer_sound_dialog.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/adhan_service.dart';
import '../../services/notification_service.dart';
import '../../utils/enums.dart';
import '../../utils/url_helper.dart';
import '../home/cubits/prayer_times_cubit.dart';
import 'cubits/settings_cubit.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static const String _playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.ammarismail.zad_almuslim';

  Future<void> _launchStoreRating() async {
    try {
      await UrlHelper.launchWebUrl(_playStoreUrl);
    } catch (_) {}
  }

  Future<void> _shareApp() async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          title: 'مشاركة تطبيق زاد المسلم',
          text:
              'تطبيق زاد المسلم - مواقيت الصلاة، الأذكار اليومية، أدعية حسب شعورك، ودليل العبادات:\n$_playStoreUrl',
        ),
      );
    } catch (_) {}
  }

  Future<void> _showLocationRequiredDialog(BuildContext context) {
    return AppDialog.show(
      context,
      icon: Icons.location_off_rounded,
      iconColor: Colors.orange,
      title: 'الموقع مطلوب',
      content: 'يرجى تحديد موقعك أولاً لحساب مواقيت الصلاة بدقة وتفعيل الإشعارات.',
      actions: [
        TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء', style: TextStyle(color: AppColors.hint)),
        ),
        TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () {
            Navigator.pop(context);
            context.read<PrayerTimesCubit>().refreshLocation();
          },
          child: const Text('تحديد عبر GPS', style: TextStyle(color: AppColors.primary)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () {
            Navigator.pop(context);
            if (context.mounted) {
              LocationPickerSheet.show(context);
            }
          },
          child: const Text('اختيار يدوياً'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      builder: (context, settingsState) {
        final location = context.select((PrayerTimesCubit c) => c.state.location);
        final isAuto = settingsState.selectedCalculationMethod == null;

        final String subtitleText;
        if (isAuto) {
          if (location != null) {
            final autoMethod = AdhanService.getAutoMethodForCountry(location.countryCode);
            subtitleText = 'تلقائي (${AdhanService.getCalcMethodName(autoMethod)})';
          } else {
            subtitleText = 'تلقائي';
          }
        } else {
          subtitleText = AdhanService.getCalcMethodName(settingsState.selectedCalculationMethod!);
        }

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // SECTION 1: App Settings
            Material(
              color: AppColors.darkSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppColors.darkBorder),
              ),
              clipBehavior: Clip.antiAlias, // So splash doesn't bleed outside the rounded corners
              child: Column(
                children: [
                  SwitchListTile.adaptive(
                    activeThumbColor: Colors.white,
                    activeTrackColor: AppColors.secondary,
                    inactiveTrackColor: AppColors.darkPageBG,
                    title: const Text(
                      'تفعيل إشعارات الصلاة',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    value: settingsState.prayerNotifications,
                    onChanged: (val) async {
                      if (val && location == null) {
                        await _showLocationRequiredDialog(context);
                        return;
                      }
                      await context.read<SettingsCubit>().togglePrayerNotifications(
                        val,
                        location: location,
                      );
                    },
                  ),
                  const Divider(color: AppColors.darkBorder, height: 1),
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
                  const Divider(color: AppColors.darkBorder, height: 1),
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
                    onChanged: (val) async {
                      if (val && location == null) {
                        await _showLocationRequiredDialog(context);
                        return;
                      }
                      await context.read<SettingsCubit>().toggleMorningNightAzkar(
                        val,
                        location: location,
                      );
                    },
                  ),
                  const Divider(color: AppColors.darkBorder, height: 1),
                  ListTile(
                    title: const Text('الموقع', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      location == null
                          ? 'لم يتم تحديد الموقع'
                          : '${location.city}، ${location.country} (${location.source == LocationSource.manual ? 'يدوي' : 'GPS'})',
                      style: const TextStyle(fontSize: 12, color: AppColors.hint),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, color: AppColors.hint, size: 16),
                    onTap: () => LocationPickerSheet.show(context),
                  ),
                  const Divider(color: AppColors.darkBorder, height: 1),
                  ListTile(
                    title: const Text(
                      'طريقة الحساب',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      subtitleText,
                      style: const TextStyle(fontSize: 12, color: AppColors.hint),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, color: AppColors.hint, size: 16),
                    onTap: () => CalculationMethodDialog.show(context),
                  ),
                  const Divider(color: AppColors.darkBorder, height: 1),
                  ListTile(
                    title: const Text(
                      'تعديل التاريخ الهجري',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${DateTime.now().toHijriString(offsetDays: settingsState.hijriOffset)} (${switch (settingsState.hijriOffset) {
                        -2 => '-٢ يوم',
                        -1 => '-١ يوم',
                        1 => '+١ يوم',
                        2 => '+٢ يوم',
                        _ => 'تلقائي',
                      }})',
                      style: const TextStyle(fontSize: 12, color: AppColors.hint),
                    ),
                    trailing: const Icon(Icons.arrow_forward_ios, color: AppColors.hint, size: 16),
                    onTap: () => HijriOffsetDialog.show(context),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // SECTION 2: Information & Support
            Material(
              color: AppColors.darkSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppColors.darkBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    title: const Text(
                      'شارك التطبيق',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    leading: const Icon(Icons.share_outlined, color: AppColors.hint),
                    onTap: _shareApp,
                  ),
                  const Divider(color: AppColors.darkBorder, height: 1),
                  ListTile(
                    title: const Text('قيم التطبيق', style: TextStyle(fontWeight: FontWeight.w600)),
                    leading: const Icon(Icons.star_outline, color: AppColors.hint),
                    onTap: _launchStoreRating,
                  ),
                  const Divider(color: AppColors.darkBorder, height: 1),

                  ListTile(
                    title: const Text(
                      'سياسة الخصوصية',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    leading: const Icon(Icons.privacy_tip_outlined, color: AppColors.hint),
                    onTap: () => UrlHelper.launchWebUrl(
                      'https://3dpixels.github.io/zad-almuslim/privacy-policy.html',
                    ),
                  ),
                  const Divider(color: AppColors.darkBorder, height: 1),
                  ListTile(
                    title: const Text(
                      'اقتراحات وشكاوى',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    leading: const Icon(Icons.email_outlined, color: AppColors.hint),
                    onTap: () {
                      AppDialog.show(
                        context,
                        icon: Icons.email_outlined,
                        title: 'اقتراحات وشكاوى',
                        content:
                            'قبل ارسال اقتراح أو شكوى، بالرجاء النظر اولا على قائمة التغييرات القادمة (الاعدادات -> اضافات قادمة)',
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('إلغاء', style: TextStyle(color: AppColors.hint)),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.black,
                            ),
                            onPressed: () {
                              Navigator.pop(context);
                              UrlHelper.launchEmail(
                                emailAddress: 'zad_almuslim2@proton.me',
                                subject: 'اقتراحات وشكاوى لتطبيق دليل المسلم',
                              );
                            },
                            label: const Text('ارسال ايميل'),
                            icon: const Icon(Icons.email_outlined),
                          ),
                        ],
                      );
                    },
                  ),
                  const Divider(color: AppColors.darkBorder, height: 1),
                  ListTile(
                    title: const Text(
                      'اضافات قادمة',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    leading: const Icon(Icons.rocket_launch_outlined, color: AppColors.hint),
                    onTap: () => showChangelogSheet(context),
                  ),
                  const Divider(color: AppColors.darkBorder, height: 1),
                  ListTile(
                    title: const Text('حول المطور', style: TextStyle(fontWeight: FontWeight.w600)),
                    leading: const Icon(Icons.badge_outlined, color: AppColors.hint),
                    trailing: const Icon(Icons.arrow_forward_ios, color: AppColors.hint, size: 16),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const DeveloperPortfolioPage()),
                      );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // SECTION 3: Notification Sound Testing (uncomment with NotificationService & enums imports for dev testing)
            Material(
              color: AppColors.darkSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppColors.darkBorder),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  const ListTile(
                    dense: true,
                    leading: Icon(Icons.science_outlined, color: AppColors.primary),
                    title: Text(
                      'تجربة أصوات الإشعارات',
                      style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                    ),
                  ),
                  const Divider(color: AppColors.darkBorder, height: 1),
                  ListTile(
                    leading: const Icon(Icons.notifications_active_outlined, color: AppColors.hint),
                    title: const Text(
                      'تجربة الصوت الافتراضي',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'إشعار فوري بصوت النظام الافتراضي',
                      style: TextStyle(fontSize: 12, color: AppColors.hint),
                    ),
                    onTap: () => NotificationService().showImmediate(
                      id: 9001,
                      title: 'تجربة الإشعار',
                      body: 'إشعار فوري بالصوت الافتراضي للنظام',
                    ),
                  ),
                  const Divider(color: AppColors.darkBorder, height: 1),
                  ListTile(
                    leading: const Icon(Icons.music_note_outlined, color: AppColors.hint),
                    title: const Text(
                      'تجربة الصوت القصير',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'إشعار فوري بصوت التكبير القصير',
                      style: TextStyle(fontSize: 12, color: AppColors.hint),
                    ),
                    onTap: () => NotificationService().showImmediate(
                      id: 9002,
                      title: 'تجربة الصوت القصير',
                      body: 'إشعار فوري بصوت التكبير القصير',
                      sound: PrayerNotificationSound.shortTakbeer,
                    ),
                  ),
                  const Divider(color: AppColors.darkBorder, height: 1),
                  ListTile(
                    leading: const Icon(Icons.graphic_eq_outlined, color: AppColors.hint),
                    title: const Text(
                      'تجربة الصوت الطويل',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'إشعار فوري بصوت الأذان الكامل',
                      style: TextStyle(fontSize: 12, color: AppColors.hint),
                    ),
                    onTap: () => NotificationService().showImmediate(
                      id: 9003,
                      title: 'تجربة الصوت الطويل',
                      body: 'إشعار فوري بصوت الأذان الكامل',
                      sound: PrayerNotificationSound.fullAdhan,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
