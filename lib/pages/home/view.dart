import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:project_azkar/data/models/user_location.dart';
import 'package:project_azkar/pages/home/widgets/permission_dialog.dart';

import '../../services/cache_service.dart';
import '../../utils/app_colors.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/location_picker_sheet.dart';
import '../settings/cubits/settings_cubit.dart';
import 'body.dart';
import 'cubits/prayer_times_cubit.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with AutomaticKeepAliveClientMixin, WidgetsBindingObserver {
  bool _isLocationDialogOpen = false;

  // Setting this to true tells Flutter not to destroy the widget
  @override
  bool get wantKeepAlive => true;

  void _dismissLocationDialogIfOpen() {
    if (_isLocationDialogOpen && mounted && Navigator.of(context).canPop()) {
      _isLocationDialogOpen = false;
      Navigator.of(context).pop();
    }
  }

  void _showPermissionDialog({
    required String title,
    required String content,
    bool isPermanent = false,
    bool isServiceDisabled = false,
  }) {
    _isLocationDialogOpen = true;
    PermissionDialog.show(
      context,
      title: title,
      content: content,
      isPermanent: isPermanent,
      isServiceDisabled: isServiceDisabled,
    ).whenComplete(() => _isLocationDialogOpen = false);
  }

  /// We call this function because the home bloc listener might not
  /// be yet attached before the location is resolved, so we need to
  /// check if the location is resolved and schedule notifications if it is.
  void _syncNotificationsIfSettled() {
    if (!mounted) return;
    final prayerState = context.read<PrayerTimesCubit>().state;
    if (prayerState.location != null &&
        prayerState.locationStatus != LocationStatus.initial &&
        prayerState.locationStatus != LocationStatus.loading) {
      context.read<SettingsCubit>().scheduleNotifications(location: prayerState.location);
    }
  }

  /// Shows a friendly one-time setup dialog on first launch before triggering OS permission popups.
  void _maybeShowWelcomeLocationDialog() {
    if (!mounted || CacheService.getLocationPromptSeen()) {
      return;
    }
    final prayerState = context.read<PrayerTimesCubit>().state;
    if (prayerState.location != null ||
        prayerState.locationStatus != LocationStatus.awaitingSetup) {
      return;
    }

    CacheService.cacheLocationPromptSeen(true);

    _isLocationDialogOpen = true;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AppDialog(
        icon: Icons.location_on_outlined,
        iconColor: AppColors.primary,
        title: 'تحديد موقعك لمواقيت الصلاة',
        content:
            'لحساب مواقيت الصلاة بدقة وتفعيل تنبيهات الأذان، يمكنك السماح بتحديد موقعك تلقائياً أو اختيار مدينتك يدوياً.\n\nيُحفظ موقعك على جهازك فقط ولا يُرسل لأي خادم خارجي.',
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () {
              _isLocationDialogOpen = false;
              Navigator.of(dialogContext).pop();
            },
            child: const Text('لاحقاً', style: TextStyle(color: AppColors.hint)),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: () {
              _isLocationDialogOpen = false;
              Navigator.of(dialogContext).pop();
              if (mounted) {
                LocationPickerSheet.show(context);
              }
            },
            icon: const Icon(
              Icons.edit_location_alt_outlined,
              size: 16,
              color: AppColors.primary,
            ),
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
              _isLocationDialogOpen = false;
              Navigator.of(dialogContext).pop();
              if (mounted) {
                context.read<PrayerTimesCubit>().useGpsLocation();
              }
            },
            child: const Text('تحديد عبر GPS'),
          ),
        ],
      ),
    ).whenComplete(() => _isLocationDialogOpen = false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncNotificationsIfSettled();
      _maybeShowWelcomeLocationDialog();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _handleAppResumed() async {
    await context.read<PrayerTimesCubit>().onAppResumed();
    if (!mounted) return;
    _syncNotificationsIfSettled();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _handleAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    // This super call is required for the mixin to work correctly
    super.build(context);
    return MultiBlocListener(
      listeners: [
        BlocListener<PrayerTimesCubit, PrayerTimesState>(
          listenWhen: (previous, current) => previous.locationStatus != current.locationStatus,
          listener: (context, state) {
            _dismissLocationDialogIfOpen();

            if (state.location?.source == LocationSource.manual) return;

            if (state.locationStatus == LocationStatus.awaitingSetup) {
              _maybeShowWelcomeLocationDialog();
            } else if (state.locationStatus == LocationStatus.serviceDisabled) {
              _showPermissionDialog(
                title: 'خدمة الموقع معطلة',
                content: 'يرجى تفعيل خدمة الموقع.',
                isServiceDisabled: true,
              );
            } else if (state.locationStatus == LocationStatus.permissionDenied) {
              _showPermissionDialog(
                title: 'صلاحية مطلوبة',
                content: 'التطبيق يحتاج إلى صلاحية الموقع.',
              );
            } else if (state.locationStatus == LocationStatus.permissionPermanentlyDenied) {
              _showPermissionDialog(
                title: 'صلاحية مرفوضة نهائياً',
                content:
                    'تم رفض صلاحية الموقع نهائياً. يمكنك تفعيلها من الإعدادات أو اختيار مدينتك يدوياً.',
                isPermanent: true,
              );
            }
          },
        ),
        BlocListener<PrayerTimesCubit, PrayerTimesState>(
          listenWhen: (previous, current) {
            // Wait until location resolution has settled and a real location exists
            final isCurrentResolved =
                current.locationStatus != LocationStatus.initial &&
                current.locationStatus != LocationStatus.loading &&
                current.location != null;
            final wasPending =
                previous.locationStatus == LocationStatus.initial ||
                previous.locationStatus == LocationStatus.loading;
            final locationChanged = previous.location != current.location;

            return isCurrentResolved && (wasPending || locationChanged);
          },
          listener: (context, state) {
            context.read<SettingsCubit>().scheduleNotifications(
              location: state.location,
              force: state.isManualRefresh && state.locationStatus == LocationStatus.success,
            );
          },
        ),
        BlocListener<SettingsCubit, SettingsState>(
          listenWhen: (previous, current) =>
              previous.selectedCalculationMethod != current.selectedCalculationMethod ||
              previous.hijriOffset != current.hijriOffset,
          listener: (context, state) {
            context.read<PrayerTimesCubit>().calculatePrayers();
          },
        ),
      ],
      child: const Body(),
    );
  }
}
