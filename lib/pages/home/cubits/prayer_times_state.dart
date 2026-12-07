part of 'prayer_times_cubit.dart';

/// Represents the lifecycle stage of location acquisition for UI feedback and listeners.
enum LocationStatus {
  initial,
  awaitingSetup,
  loading,
  success,
  serviceDisabled,
  permissionDenied,
  permissionPermanentlyDenied,
  error,
}

/// Immutable state managed by [PrayerTimesCubit] for location status, prayers list, and timer target.
class PrayerTimesState extends Equatable {
  /// Current status of the GPS/location fetch (drives spinner, dialogs, and OfflineBanner).
  final LocationStatus locationStatus;

  /// Active resolved/cached/manual location; `null` only on first launch before any location exists.
  final UserLocation? location;

  /// True while a pull-to-refresh is in progress; passed as `force` to resync notifications.
  final bool isManualRefresh;

  // --- Prayer Data ---

  /// Today's 6 prayer entries (Fajr through Isha) formatted for the home card.
  final List<PrayerTimeModel> prayers;

  /// Name of the active/upcoming prayer displayed or targeted by the timer.
  final String currentPrayerName;

  /// Index inside [prayers] (0..5) used to auto-scroll the active prayer to center; `-1` if unset.
  final int currentPrayerIndex;

  /// Target [DateTime] for `TimeRemainingContainer` (either upcoming Adhan or current Adhan in post-Adhan mode).
  final DateTime? timerTarget;

  /// True for 25 minutes after a prayer Adhan (except Sunrise), switching timer from countdown to count-up.
  final bool isPostAdhan;

  const PrayerTimesState({
    this.locationStatus = LocationStatus.initial, // Initial status before startup load runs.
    this.location, // Active location (null until cached, fetched, or selected).
    this.isManualRefresh = false, // Defaults to false unless pull-to-refresh is active.
    this.prayers = const [], // Empty list until prayer calculation completes.
    this.currentPrayerName = '', // Empty until a target prayer is identified.
    this.currentPrayerIndex = -1, // -1 indicates no prayer row is highlighted yet.
    this.timerTarget, // Target countdown/count-up timestamp.
    this.isPostAdhan = false, // Defaults to pre-Adhan countdown mode.
  });

  /// Returns a copy of [PrayerTimesState] overriding only the supplied fields.
  PrayerTimesState copyWith({
    LocationStatus? locationStatus,
    UserLocation? location,
    bool? isManualRefresh,
    List<PrayerTimeModel>? prayers,
    String? currentPrayerName,
    int? currentPrayerIndex,
    DateTime? timerTarget,
    bool? isPostAdhan,
  }) {
    return PrayerTimesState(
      locationStatus: locationStatus ?? this.locationStatus,
      location: location ?? this.location,
      isManualRefresh: isManualRefresh ?? this.isManualRefresh,
      prayers: prayers ?? this.prayers,
      currentPrayerName: currentPrayerName ?? this.currentPrayerName,
      currentPrayerIndex: currentPrayerIndex ?? this.currentPrayerIndex,
      timerTarget: timerTarget ?? this.timerTarget,
      isPostAdhan: isPostAdhan ?? this.isPostAdhan,
    );
  }

  @override
  List<Object?> get props => [
    locationStatus,
    location,
    isManualRefresh,
    prayers,
    currentPrayerName,
    currentPrayerIndex,
    timerTarget,
    isPostAdhan,
  ];
}
