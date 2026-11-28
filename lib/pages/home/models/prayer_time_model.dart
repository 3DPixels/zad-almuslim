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
    required this.name,
    required this.timeString,
    required this.time,
    this.isPassed = false,
    this.isCurrent = false,
  });

  PrayerTimeModel copyWith({
    String? name,
    String? timeString,
    DateTime? time,
    bool? isPassed,
    bool? isCurrent,
  }) {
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
