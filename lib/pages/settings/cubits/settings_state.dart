part of 'settings_cubit.dart';

class SettingsState extends Equatable {
  /// Whether the 5 daily prayer + Shurooq notifications toggle is ON.
  final bool prayerNotifications;

  /// Legacy/reserved toggle for hourly daily Azkar reminders (currently unused in UI).
  final bool dailyAzkarNotifications;

  /// Whether morning (Fajr + 10m) and evening (Asr + 10m) Azkar notifications are ON.
  final bool morningNightAzkarNotifications;

  /// User-selected prayer calculation method override; `null` means Auto by country.
  final CalculationMethod? selectedCalculationMethod;

  const SettingsState({
    this.prayerNotifications = false,
    this.dailyAzkarNotifications = false,
    this.morningNightAzkarNotifications = false,
    this.selectedCalculationMethod,
  });

  SettingsState copyWith({
    bool? prayerNotifications,
    bool? dailyAzkarNotifications,
    bool? morningNightAzkarNotifications,
    CalculationMethod? selectedCalculationMethod,
    /// When `true`, explicitly resets [selectedCalculationMethod] back to `null` (Auto).
    bool clearCalculationMethod = false,
  }) {
    return SettingsState(
      prayerNotifications: prayerNotifications ?? this.prayerNotifications,
      dailyAzkarNotifications:
          dailyAzkarNotifications ?? this.dailyAzkarNotifications,
      morningNightAzkarNotifications:
          morningNightAzkarNotifications ?? this.morningNightAzkarNotifications,
      // If clear is true, force it to null. Otherwise, use the new method or fallback to current.
      selectedCalculationMethod: clearCalculationMethod
          ? null
          : (selectedCalculationMethod ?? this.selectedCalculationMethod),
    );
  }

  @override
  List<Object?> get props => [
    prayerNotifications,
    dailyAzkarNotifications,
    morningNightAzkarNotifications,
    selectedCalculationMethod,
  ];
}
