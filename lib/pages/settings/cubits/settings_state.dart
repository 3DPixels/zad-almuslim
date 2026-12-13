part of 'settings_cubit.dart';

/// Outcome returned when toggling prayer or Azkar notifications so the UI can
/// distinguish missing location, denied OS permissions, busy state, and sync errors.
enum NotificationToggleResult {
  updated,
  missingLocation,
  permissionDenied,
  busy,
  error,
}

/// Outcome returned when scheduling the 5-second troubleshooting test notification.
enum TestNotificationResult { scheduled, permissionDenied, error }

/// Immutable state managed by [SettingsCubit] for notification toggles, calculation method,
/// Hijri offset, prayer notification sound, and busy state during hydration/scheduling.
class SettingsState extends Equatable {
  final bool prayerNotifications;
  final bool morningNightAzkarNotifications;
  final CalculationMethod? selectedCalculationMethod;
  final int hijriOffset;
  final PrayerNotificationSound prayerNotificationSound;

  /// True while `_init()` hydration or a toggle's permission/caching/scheduling flow is in flight,
  /// disabling the notification switches so rapid taps cannot overlap.
  final bool isBusy;

  const SettingsState({
    this.prayerNotifications = false,
    this.morningNightAzkarNotifications = false,
    this.selectedCalculationMethod, // Null means Auto mode by countryCode.
    this.hijriOffset = 0, // Defaults to 0 (no Hijri day adjustment).
    this.prayerNotificationSound = PrayerNotificationSound.systemDefault,
    this.isBusy = false,
  });

  SettingsState copyWith({
    bool? prayerNotifications,
    bool? morningNightAzkarNotifications,
    CalculationMethod? selectedCalculationMethod,
    bool clearCalculationMethod = false,
    int? hijriOffset,
    PrayerNotificationSound? prayerNotificationSound,
    bool? isBusy,
  }) {
    return SettingsState(
      prayerNotifications: prayerNotifications ?? this.prayerNotifications,
      morningNightAzkarNotifications:
          morningNightAzkarNotifications ?? this.morningNightAzkarNotifications,
      selectedCalculationMethod: clearCalculationMethod
          ? null
          : (selectedCalculationMethod ?? this.selectedCalculationMethod),
      hijriOffset: hijriOffset ?? this.hijriOffset,
      prayerNotificationSound: prayerNotificationSound ?? this.prayerNotificationSound,
      isBusy: isBusy ?? this.isBusy,
    );
  }

  @override
  List<Object?> get props => [
    prayerNotifications,
    morningNightAzkarNotifications,
    selectedCalculationMethod,
    hijriOffset,
    prayerNotificationSound,
    isBusy,
  ];
}
