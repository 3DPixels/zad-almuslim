import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/user_location.dart';
import '../../utils/app_colors.dart';
import '../../utils/enums.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/app_snack_bar.dart';
import '../home/cubits/prayer_times_cubit.dart';
import 'cubits/settings_cubit.dart';
import 'widgets/adhan_reciter_dialog.dart';
import 'widgets/notification_behaviour_selector.dart';
import 'widgets/settings_dialogs.dart';
import 'widgets/settings_section_card.dart';

/// Settings screen for editing prayer/Azkar notifications, notification behaviour,
/// and Adhan reciter in draft state before applying them together.
class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  State<NotificationSettingsPage> createState() => _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  // Local UI draft values applied together when tapping "تطبيق".
  late bool _prayerNotifications;
  late bool _azkarNotifications;
  late NotificationBehaviour _notificationBehaviour;
  late AdhanReciter _reciter;

  bool _isUnsavedDialogOpen = false;

  @override
  void initState() {
    super.initState();
    final initial = context.read<SettingsCubit>().state;
    _prayerNotifications = initial.prayerNotifications;
    _azkarNotifications = initial.morningNightAzkarNotifications;
    _notificationBehaviour = initial.notificationBehaviour;
    _reciter = initial.adhanReciter;
  }

  /// Returns `true` if any local draft field differs from [saved].
  bool _hasUnsavedChanges(SettingsState saved) {
    return _prayerNotifications != saved.prayerNotifications ||
        _azkarNotifications != saved.morningNightAzkarNotifications ||
        _notificationBehaviour != saved.notificationBehaviour ||
        _reciter != saved.adhanReciter;
  }

  Future<void> _onToggleDraft({
    required bool value,
    required UserLocation? location,
    required bool isPrayer,
  }) async {
    if (value && location == null) {
      await SettingsDialogs.showLocationRequired(context);
      return;
    }
    setState(() {
      if (isPrayer) {
        _prayerNotifications = value;
      } else {
        _azkarNotifications = value;
      }
    });
  }

  Future<void> _openReciterDialog() async {
    final picked = await AdhanReciterDialog.show(
      context,
      initialReciter: _reciter,
      notificationBehaviour: _notificationBehaviour,
    );
    if (picked != null && mounted) {
      setState(() => _reciter = picked);
    }
  }

  /// Submits the current draft to [SettingsCubit], popping only when [popOnSuccess] is `true`.
  Future<void> _applyChanges({required bool popOnSuccess}) async {
    final location = context.read<PrayerTimesCubit>().state.location;
    final cubit = context.read<SettingsCubit>();
    final messenger = ScaffoldMessenger.of(context);

    final result = await cubit.applyNotificationSettings(
      prayerNotifications: _prayerNotifications,
      morningNightAzkarNotifications: _azkarNotifications,
      notificationBehaviour: _notificationBehaviour,
      adhanReciter: _reciter,
      location: location,
    );

    if (!mounted) return;

    switch (result) {
      case NotificationToggleResult.updated:
        if (popOnSuccess) {
          Navigator.pop(context);
        } else {
          AppSnackBar.show(
            messenger: messenger,
            message: 'تم حفظ إعدادات الإشعارات',
            icon: Icons.check_circle_outline_rounded,
            iconColor: AppColors.primary,
          );
        }
      case NotificationToggleResult.missingLocation:
        await SettingsDialogs.showLocationRequired(context);
      case NotificationToggleResult.permissionDenied:
        await SettingsDialogs.showNotificationPermissionRequired(context);
      case NotificationToggleResult.error:
        AppSnackBar.show(
          messenger: messenger,
          message: 'تعذر جدولة الإشعارات، يرجى المحاولة مرة أخرى',
          icon: Icons.error_outline_rounded,
          iconColor: Colors.orange,
        );
      case NotificationToggleResult.busy:
        break;
    }
  }

  /// Prompts the user to apply or discard unsaved changes when leaving this page.
  Future<void> _showUnsavedChangesDialog() async {
    if (_isUnsavedDialogOpen) return;
    _isUnsavedDialogOpen = true;

    try {
      final shouldApply = await AppDialog.show<bool>(
        context,
        icon: Icons.save_outlined,
        title: 'تغييرات غير محفوظة',
        content: 'لديك تغييرات لم يتم تطبيقها. هل تريد تطبيقها قبل المغادرة؟',
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('تجاهل', style: TextStyle(color: AppColors.hint)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.black,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('تطبيق'),
          ),
        ],
      );

      if (!mounted || shouldApply == null) return;
      if (shouldApply) {
        await _applyChanges(popOnSuccess: true);
      } else {
        Navigator.pop(context);
      }
    } finally {
      _isUnsavedDialogOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsState = context.watch<SettingsCubit>().state;
    final location = context.select((PrayerTimesCubit c) => c.state.location);
    final isBusy = settingsState.isBusy;
    final hasChanges = _hasUnsavedChanges(settingsState);
    final hasSavedNotifications =
        settingsState.prayerNotifications || settingsState.morningNightAzkarNotifications;

    return PopScope(
      canPop: !hasChanges && !isBusy,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || isBusy) return;
        unawaited(_showUnsavedChangesDialog());
      },
      child: Scaffold(
        backgroundColor: AppColors.darkPageBG,
        appBar: AppBar(
          title: const Text(
            'إعدادات الإشعارات',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          leading: IconButton(
            onPressed: isBusy ? null : () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              children: [
                SettingsSectionCard(
                  isBusy: isBusy,
                  children: [
                    SwitchListTile.adaptive(
                      activeThumbColor: Colors.white,
                      activeTrackColor: AppColors.secondary,
                      inactiveTrackColor: AppColors.darkPageBG,
                      title: const Text(
                        'تفعيل إشعارات الصلاة',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      value: _prayerNotifications,
                      onChanged: isBusy
                          ? null
                          : (val) => _onToggleDraft(value: val, location: location, isPrayer: true),
                    ),
                    SwitchListTile.adaptive(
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
                      value: _azkarNotifications,
                      onChanged: isBusy
                          ? null
                          : (val) =>
                                _onToggleDraft(value: val, location: location, isPrayer: false),
                    ),
                    NotificationBehaviourSelector(
                      selected: _notificationBehaviour,
                      isBusy: isBusy,
                      onSelected: (option) => setState(() => _notificationBehaviour = option),
                    ),
                    ListTile(
                      enabled: !isBusy && _notificationBehaviour.usesCustomAudio,
                      title: const Text(
                        'صوت المؤذن',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        _notificationBehaviour.usesCustomAudio
                            ? _reciter.label
                            : 'متاح مع التكبير القصير والأذان الكامل',
                        style: const TextStyle(fontSize: 12, color: AppColors.hint),
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios,
                        color: AppColors.hint,
                        size: 16,
                      ),
                      onTap: (isBusy || !_notificationBehaviour.usesCustomAudio)
                          ? null
                          : _openReciterDialog,
                    ),
                    if (hasSavedNotifications)
                      ListTile(
                        enabled: !isBusy,
                        // Force LTR so Material's `?` icon is not mirrored in RTL.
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
                        trailing: const Icon(
                          Icons.arrow_forward_ios,
                          color: AppColors.hint,
                          size: 16,
                        ),
                        onTap: isBusy
                            ? null
                            : () => SettingsDialogs.showNotificationTroubleshooting(context),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.black,
                      disabledBackgroundColor: AppColors.darkSurface,
                      disabledForegroundColor: AppColors.hint,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: (hasChanges && !isBusy)
                        ? () => _applyChanges(popOnSuccess: false)
                        : null,
                    child: Text(
                      isBusy ? 'جاري التطبيق...' : 'تطبيق',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
