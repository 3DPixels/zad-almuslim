import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:project_azkar/data/models/user_location.dart';
import 'package:project_azkar/pages/home/widgets/permission_dialog.dart';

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
  // Setting this to true tells Flutter not to destroy the widget
  @override
  bool get wantKeepAlive => true;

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncNotificationsIfSettled());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<PrayerTimesCubit>().onAppResumed();
      _syncNotificationsIfSettled();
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
            if (state.location?.source == LocationSource.manual) return;

            if (state.locationStatus == LocationStatus.serviceDisabled) {
              PermissionDialog.show(
                context,
                title: 'خدمة الموقع معطلة',
                content: 'يرجى تفعيل خدمة الموقع.',
                isServiceDisabled: true,
              );
            } else if (state.locationStatus == LocationStatus.permissionDenied) {
              PermissionDialog.show(
                context,
                title: 'صلاحية مطلوبة',
                content: 'التطبيق يحتاج إلى صلاحية الموقع.',
              );
            } else if (state.locationStatus == LocationStatus.permissionPermanentlyDenied) {
              PermissionDialog.show(
                context,
                title: 'صلاحية مرفوضة نهائياً',
                content: 'التطبيق لا يعمل بدون صلاحية الموقع.',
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
              force: state.isManualRefresh,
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
