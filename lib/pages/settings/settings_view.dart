import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:project_azkar/data/models/user_location.dart';
import 'package:project_azkar/pages/settings/changelog_sheet.dart';
import 'package:project_azkar/pages/settings/developer_profile_page.dart';
import 'package:project_azkar/utils/app_colors.dart';
import 'package:project_azkar/widgets/app_dialog.dart';
import 'package:project_azkar/widgets/location_picker_sheet.dart';

import '../../services/adhan_service.dart';
import '../../utils/url_helper.dart';
import '../home/cubits/prayer_times_cubit.dart';
import 'cubits/settings_cubit.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _showLocationRequiredDialog(BuildContext context) {
    return AppDialog.show(
      context,
      icon: Icons.location_off_rounded,
      iconColor: Colors.orange,
      title: 'الموقع مطلوب',
      content:
          'يرجى تحديد موقعك أولاً لحساب مواقيت الصلاة بدقة وتفعيل الإشعارات.',
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء', style: TextStyle(color: AppColors.hint)),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            context.read<PrayerTimesCubit>().refreshLocation();
          },
          child: const Text(
            'تحديد عبر GPS',
            style: TextStyle(color: AppColors.primary),
          ),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.black,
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
        final location = context.select(
          (PrayerTimesCubit c) => c.state.location,
        );
        final isAuto = settingsState.selectedCalculationMethod == null;

        final String subtitleText;
        if (isAuto) {
          if (location != null) {
            final autoMethod = AdhanService.getAutoMethodForCountry(
              location.country,
            );
            subtitleText = 'تلقائي (${AdhanService.getMethodName(autoMethod)})';
          } else {
            subtitleText = 'تلقائي';
          }
        } else {
          subtitleText = AdhanService.getMethodName(
            settingsState.selectedCalculationMethod!,
          );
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
              clipBehavior: Clip
                  .antiAlias, // So splash doesn't bleed outside the rounded corners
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
                      await context
                          .read<SettingsCubit>()
                          .togglePrayerNotifications(val, location: location);
                    },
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
                      await context
                          .read<SettingsCubit>()
                          .toggleMorningNightAzkar(val, location: location);
                    },
                  ),
                  const Divider(color: AppColors.darkBorder, height: 1),
                  ListTile(
                    title: const Text(
                      'الموقع',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      location == null
                          ? 'لم يتم تحديد الموقع'
                          : '${location.city}، ${location.country} (${location.source == LocationSource.manual ? 'يدوي' : 'GPS'})',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.hint,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios,
                      color: AppColors.hint,
                      size: 16,
                    ),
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
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.hint,
                      ),
                    ),
                    // trailing: const Icon(
                    //   Icons.arrow_forward_ios,
                    //   color: AppColors.hint,
                    //   size: 16,
                    // ),
                    // onTap: () {
                    //   showDialog(
                    //     context: context,
                    //     builder: (context) => const CalculationMethodDialog(),
                    //   );
                    // },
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
                  // ListTile(
                  //   title: const Text(
                  //     'شارك التطبيق',
                  //     style: TextStyle(fontWeight: FontWeight.w600),
                  //   ),
                  //   leading: const Icon(
                  //     Icons.share_outlined,
                  //     color: AppColors.hint,
                  //   ),
                  //   onTap: () {
                  //     SharePlus.instance.share(
                  //       ShareParams(
                  //         title: 'App share',
                  //         text:
                  //             'حمل تطبيق أذكار ومواقيت الصلاة الآن: https://play.google.com/store/apps/details?id=com.yourcompany.projectazkar',
                  //       ),
                  //     );
                  //   },
                  // ),
                  // const Divider(color: AppColors.darkBorder, height: 1),
                  // ListTile(
                  //   title: const Text(
                  //     'قيم التطبيق',
                  //     style: TextStyle(fontWeight: FontWeight.w600),
                  //   ),
                  //   leading: const Icon(
                  //     Icons.star_outline,
                  //     color: AppColors.hint,
                  //   ),
                  //   onTap: _launchStoreRating,
                  // ),
                  // const Divider(color: AppColors.darkBorder, height: 1),

                  ListTile(
                    title: const Text(
                      'سياسة الخصوصية',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    leading: const Icon(
                      Icons.privacy_tip_outlined,
                      color: AppColors.hint,
                    ),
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
                    leading: const Icon(
                      Icons.email_outlined,
                      color: AppColors.hint,
                    ),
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
                            child: const Text(
                              'إلغاء',
                              style: TextStyle(color: AppColors.hint),
                            ),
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
                    leading: const Icon(
                      Icons.rocket_launch_outlined,
                      color: AppColors.hint,
                    ),
                    onTap: () => showChangelogSheet(context),
                  ),
                  const Divider(color: AppColors.darkBorder, height: 1),
                  ListTile(
                    title: const Text(
                      'حول المطور',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    leading: const Icon(
                      Icons.badge_outlined,
                      color: AppColors.hint,
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios,
                      color: AppColors.hint,
                      size: 16,
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const DeveloperProfilePage(),
                        ),
                      );
                    },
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
