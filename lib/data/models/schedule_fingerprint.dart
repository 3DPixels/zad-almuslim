import 'package:equatable/equatable.dart';

/// Captures the exact parameters used for the last scheduled notification batch
/// so redundant re-scheduling can be skipped safely without stale alarms.
class ScheduleFingerprint extends Equatable {
  /// Calendar date (`yyyy-MM-dd`) of the furthest scheduled day (`today + 6`),
  /// used to detect when fewer than 3 days of alarms remain.
  final String lastScheduledDate;

  /// Latitude at the time the notifications were scheduled (used for 20km drift checks).
  final double latitude;

  /// Longitude at the time the notifications were scheduled (used for 20km drift checks).
  final double longitude;

  /// Name of the effective `CalculationMethod` used (e.g., `'egyptian'`),
  /// so changing method or resolving to a different country invalidates the old schedule.
  final String effectiveMethodName;

  /// IANA timezone identifier active during scheduling (e.g., `'Africa/Cairo'`),
  /// so traveling across timezones forces a reschedule.
  final String timezone;

  /// Whether prayer notifications were enabled in this scheduled batch.
  final bool prayersEnabled;

  /// Whether morning/evening Azkar notifications were enabled in this scheduled batch.
  final bool azkarEnabled;

  const ScheduleFingerprint({
    required this.lastScheduledDate,
    required this.latitude,
    required this.longitude,
    required this.effectiveMethodName,
    required this.timezone,
    required this.prayersEnabled,
    required this.azkarEnabled,
  });

  /// Formats a local calendar date as zero-padded `yyyy-MM-dd`.
  static String formatCalendarDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Map<String, dynamic> toJson() => {
    'lastScheduledDate': lastScheduledDate,
    'latitude': latitude,
    'longitude': longitude,
    'effectiveMethodName': effectiveMethodName,
    'timezone': timezone,
    'prayersEnabled': prayersEnabled,
    'azkarEnabled': azkarEnabled,
  };

  /// Safely parses a JSON map into [ScheduleFingerprint], returning `null` if invalid.
  static ScheduleFingerprint? tryFromJson(Map<String, dynamic> json) {
    final lastDate = json['lastScheduledDate'];
    final lat = json['latitude'];
    final lng = json['longitude'];
    final method = json['effectiveMethodName'];
    final tz = json['timezone'];
    final prayers = json['prayersEnabled'];
    final azkar = json['azkarEnabled'];

    if (lastDate is! String ||
        lat is! num ||
        lng is! num ||
        method is! String ||
        tz is! String ||
        prayers is! bool ||
        azkar is! bool) {
      return null;
    }

    return ScheduleFingerprint(
      lastScheduledDate: lastDate,
      latitude: lat.toDouble(),
      longitude: lng.toDouble(),
      effectiveMethodName: method,
      timezone: tz,
      prayersEnabled: prayers,
      azkarEnabled: azkar,
    );
  }

  /// Returns `true` when the existing OS schedule still matches the current
  /// location, method, timezone, toggles, and has 3..7 calendar days left.
  bool isStillValid({
    required DateTime now,
    required double lat,
    required double lng,
    required String effectiveMethodName,
    required String timezone,
    required bool prayersEnabled,
    required bool azkarEnabled,
    required double distanceMeters,
  }) {
    if (distanceMeters >= 20000) return false;
    if (this.effectiveMethodName != effectiveMethodName) return false;
    if (this.timezone != timezone) return false;
    if (this.prayersEnabled != prayersEnabled) return false;
    if (this.azkarEnabled != azkarEnabled) return false;

    final parsedLastDate = DateTime.tryParse(lastScheduledDate);
    if (parsedLastDate == null) return false;

    // Compare UTC-normalized calendar dates so 23h/25h DST days never skew the count.
    final lastUtc = DateTime.utc(
      parsedLastDate.year,
      parsedLastDate.month,
      parsedLastDate.day,
    );
    final todayUtc = DateTime.utc(now.year, now.month, now.day);
    final daysLeft = lastUtc.difference(todayUtc).inDays;

    return daysLeft >= 3 && daysLeft <= 7;
  }

  @override
  List<Object?> get props => [
    lastScheduledDate,
    latitude,
    longitude,
    effectiveMethodName,
    timezone,
    prayersEnabled,
    azkarEnabled,
  ];
}
