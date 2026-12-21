part of 'settings_cubit.dart';

/// Outcome returned when applying notification settings.
enum NotificationToggleResult {
  updated,
  missingLocation,
  permissionDenied,
  busy,
  error,
}

/// Outcome returned when scheduling the 5-second test notification.
enum TestNotificationResult { scheduled, permissionDenied, error }

/// Immutable settings state for notifications, calculation method, Hijri offset, and busy status.
class SettingsState extends Equatable {
  final bool prayerNotifications;
  final bool morningNightAzkarNotifications;
  final CalculationMethod? selectedCalculationMethod;
  final int hijriOffset;
  final NotificationBehaviour notificationBehaviour;
  final AdhanReciter adhanReciter;

  /// True while startup hydration or alarm rescheduling is in flight.
  final bool isBusy;

  const SettingsState({
    this.prayerNotifications = false,
    this.morningNightAzkarNotifications = false,
    this.selectedCalculationMethod, // Null means Auto mode by countryCode.
    this.hijriOffset = 0, // Defaults to 0 (no Hijri day adjustment).
    this.notificationBehaviour = NotificationBehaviour.systemDefault,
    this.adhanReciter = AdhanReciter.naserAlQattamy,
    this.isBusy = false,
  });

  SettingsState copyWith({
    bool? prayerNotifications,
    bool? morningNightAzkarNotifications,
    CalculationMethod? selectedCalculationMethod,
    bool clearCalculationMethod = false,
    int? hijriOffset,
    NotificationBehaviour? notificationBehaviour,
    AdhanReciter? adhanReciter,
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
      notificationBehaviour: notificationBehaviour ?? this.notificationBehaviour,
      adhanReciter: adhanReciter ?? this.adhanReciter,
      isBusy: isBusy ?? this.isBusy,
    );
  }

  @override
  List<Object?> get props => [
    prayerNotifications,
    morningNightAzkarNotifications,
    selectedCalculationMethod,
    hijriOffset,
    notificationBehaviour,
    adhanReciter,
    isBusy,
  ];
}
