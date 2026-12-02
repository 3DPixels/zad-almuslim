import 'package:equatable/equatable.dart';

/// UI model representing a single prayer row inside the home summary card.
class PrayerTimeModel extends Equatable {
  /// Localized Arabic prayer name (e.g., `'صلاة الفجر'`).
  final String name;

  /// Pre-formatted 12-hour display string (e.g., `'٤:٥٥ ص'`).
  final String timeString;

  /// Exact local [DateTime] of the prayer used for countdown and active-slot comparisons.
  final DateTime time;

  /// True when this prayer has already occurred today (dimmed in UI; reset after Isha).
  final bool isPassed;

  /// True when this prayer is the currently targeted prayer (next Adhan or active Iqamah window).
  final bool isCurrent;

  const PrayerTimeModel({
    required this.name, // Display label for this prayer slot.
    required this.timeString, // Formatted 12-hour time string shown under the prayer name.
    required this.time, // Exact local DateTime used to match current/next prayer.
    this.isPassed = false, // Defaults to unpassed until state calculation marks earlier prayers.
    this.isCurrent = false, // Defaults to inactive until state calculation marks the active slot.
  });

  /// Returns a copy of this prayer row with updated flags or display fields.
  PrayerTimeModel copyWith({
    String? name, // Optional replacement prayer name.
    String? timeString, // Optional replacement formatted time string.
    DateTime? time, // Optional replacement DateTime.
    bool? isPassed, // Updated flag marking whether this prayer has passed today.
    bool? isCurrent, // Updated flag marking whether this prayer is currently targeted.
  }) {
    // Preserve unchanged fields while applying any passed status/display overrides.
    return PrayerTimeModel(
      name: name ?? this.name,
      timeString: timeString ?? this.timeString,
      time: time ?? this.time,
      isPassed: isPassed ?? this.isPassed,
      isCurrent: isCurrent ?? this.isCurrent,
    );
  }

  @override
  List<Object?> get props => [name, timeString, time, isPassed, isCurrent];
}
