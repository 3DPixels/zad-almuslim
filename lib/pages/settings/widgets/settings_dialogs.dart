import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:geolocator/geolocator.dart';

import '../../../utils/app_colors.dart';
import '../../../utils/url_helper.dart';
import '../../../widgets/app_dialog.dart';
import '../../../widgets/app_snack_bar.dart';
import '../../../widgets/location_picker_sheet.dart';
import '../../home/cubits/prayer_times_cubit.dart';
import '../cubits/settings_cubit.dart';

/// Collection of dialogs triggered from [SettingsPage] sections, reusing [AppDialog]
/// and shared navigation/URL helpers.
sealed class SettingsDialogs {
  static const String _dontKillMyAppUrl = 'https://dontkillmyapp.com';
  static const String _feedbackEmail = 'ammar.ismail.dev@gmail.com';

  /// Prompts the user to pick a location manually or via GPS before enabling notifications.
  static Future<void> showLocationRequired(BuildContext context) {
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
        TextButton.icon(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () {
            Navigator.pop(context);
            if (context.mounted) {
              LocationPickerSheet.show(context);
            }
          },
          icon: const Icon(Icons.edit_location_alt_outlined, size: 16, color: AppColors.primary),
          label: const Text('اختيار يدوياً', style: TextStyle(color: AppColors.primary)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () {
            Navigator.pop(context);
            context.read<PrayerTimesCubit>().useGpsLocation();
          },
          child: const Text('تحديد عبر GPS'),
        ),
      ],
    );
  }

  /// Guides the user to Android App Settings when notification or exact-alarm permission is denied.
  static Future<void> showNotificationPermissionRequired(BuildContext context) {
    return AppDialog.show(
      context,
      icon: Icons.notifications_off_rounded,
      iconColor: Colors.orange,
      title: 'صلاحية الإشعارات مطلوبة',
      content:
          'يرجى تفعيل صلاحية الإشعارات والمنبهات والتذكيرات من إعدادات التطبيق لتلقي تنبيهات الصلاة والأذكار.',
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
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: () {
            Navigator.pop(context);
            Geolocator.openAppSettings();
          },
          child: const Text('الإعدادات'),
        ),
      ],
    );
  }

  /// Displays OEM battery/background guidance (Honor, Huawei, Samsung) along with a
  /// `dontkillmyapp.com` link and a 5-second scheduled test notification trigger.
  static Future<void> showNotificationTroubleshooting(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialog(
        icon: Icons.notifications_paused_outlined,
        iconColor: Colors.orange,
        title: 'لا تصلك الإشعارات؟',
        contentWidget: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              const Text(
                'بعض الهواتف توقف الإشعارات في الخلفية لتوفير البطارية. إذا لم تصلك التنبيهات في وقتها، جرّب الآتي:',
                style: TextStyle(color: Colors.white70, height: 1.5),
              ),
              const _GuidanceTip(
                title: 'هواتف Honor و Huawei:',
                body:
                    'الإعدادات ← البطارية ← تشغيل التطبيقات ← أوقف "الإدارة تلقائياً" وفعّل التشغيل التلقائي والتشغيل في الخلفية.',
              ),
              const _GuidanceTip(
                title: 'هواتف Samsung وغيرها:',
                body:
                    'إعدادات التطبيق ← البطارية ← اختر "غير مقيد"، واستثنِ التطبيق من التطبيقات الخاملة (Sleeping apps).',
              ),
              const _GuidanceTip(
                title: 'الصلاحيات:',
                body: 'تأكد من تفعيل الإشعارات وصلاحية "المنبهات والتذكيرات" في إعدادات التطبيق.',
              ),
              const _GuidanceTip(
                title: 'مستوى الصوت:',
                body:
                    'يعمل الأذان بمستوى صوت الإشعارات في الهاتف، تأكد من رفعه وعدم تفعيل الوضع الصامت.',
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: BorderSide(color: AppColors.primary.withValues(alpha: 0.5)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
                onPressed: () async {
                  // Capture messenger and cubit synchronously before awaiting so closing the dialog stays safe.
                  final messenger = ScaffoldMessenger.of(context);
                  final settingsCubit = context.read<SettingsCubit>();
                  final result = await settingsCubit.scheduleTestNotification();

                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext);
                  }
                  if (result == TestNotificationResult.scheduled) {
                    AppSnackBar.show(
                      messenger: messenger,
                      message: 'سيصل إشعار تجريبي خلال ٥ ثوانٍ (يمكنك إغلاق الشاشة للاختبار)',
                      icon: Icons.notifications_active_outlined,
                      iconColor: AppColors.primary,
                      duration: const Duration(seconds: 4),
                    );
                  } else if (result == TestNotificationResult.permissionDenied && context.mounted) {
                    await showNotificationPermissionRequired(context);
                  } else if (result == TestNotificationResult.error) {
                    AppSnackBar.show(
                      messenger: messenger,
                      message: 'تعذر جدولة الإشعار التجريبي، يرجى المحاولة مرة أخرى',
                      icon: Icons.error_outline_rounded,
                      iconColor: Colors.orange,
                    );
                  }
                },
                icon: const Icon(Icons.notifications_active_outlined, size: 18),
                label: const Text('اختبار الإشعار (بعد ٥ ثوانٍ)'),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white70,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                ),
                onPressed: () async {
                  try {
                    await UrlHelper.launchWebUrl(_dontKillMyAppUrl);
                  } catch (_) {}
                },
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('دليل إعدادات جهازك (dontkillmyapp.com)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('إغلاق', style: TextStyle(color: AppColors.hint)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.black,
            ),
            onPressed: () {
              Navigator.pop(dialogContext);
              Geolocator.openAppSettings();
            },
            child: const Text('إعدادات التطبيق'),
          ),
        ],
      ),
    );
  }

  /// Displays the suggestions and complaints email confirmation dialog.
  static Future<void> showFeedbackEmail(BuildContext context) {
    return AppDialog.show(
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
          onPressed: () async {
            Navigator.pop(context);
            try {
              await UrlHelper.launchEmail(
                emailAddress: _feedbackEmail,
                subject: 'اقتراحات وشكاوى لتطبيق زاد المسلم',
              );
            } catch (_) {}
          },
          label: const Text('ارسال ايميل'),
          icon: const Icon(Icons.email_outlined),
        ),
      ],
    );
  }
}

class _GuidanceTip extends StatelessWidget {
  final String title;
  final String body;

  const _GuidanceTip({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.darkPageBG.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.darkBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
          ),
          Text(
            body,
            style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.45),
          ),
        ],
      ),
    );
  }
}
