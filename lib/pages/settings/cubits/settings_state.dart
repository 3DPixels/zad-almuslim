part of 'settings_cubit.dart';

/// Immutable state managed by [SettingsCubit] for notification toggles, calculation method,
/// Hijri offset, and prayer notification sound.
class SettingsState extends Equatable {
  final bool prayerNotifications;
  final bool morningNightAzkarNotifications;
  final CalculationMethod? selectedCalculationMethod;
  final int hijriOffset;
  final PrayerNotificationSound prayerNotificationSound;

  const SettingsState({
    this.prayerNotifications = false,
    this.morningNightAzkarNotifications = false,
    this.selectedCalculationMethod, // Null means Auto mode by countryCode.
    this.hijriOffset = 0, // Defaults to 0 (no Hijri day adjustment).
    this.prayerNotificationSound = PrayerNotificationSound.systemDefault,
  });

  SettingsState copyWith({
    bool? prayerNotifications,
    bool? morningNightAzkarNotifications,
    CalculationMethod? selectedCalculationMethod,
    bool clearCalculationMethod = false,
    int? hijriOffset,
    PrayerNotificationSound? prayerNotificationSound,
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
    );
  }

  @override
  List<Object?> get props => [
    prayerNotifications,
    morningNightAzkarNotifications,
    selectedCalculationMethod,
    hijriOffset,
    prayerNotificationSound,
  ];
}
