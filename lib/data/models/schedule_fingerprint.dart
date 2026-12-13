import 'package:equatable/equatable.dart';

import '../../utils/enums.dart';

/// Captures the exact parameters used for the last scheduled notification batch
/// so redundant re-scheduling can be skipped safely without stale alarms.
class ScheduleFingerprint extends Equatable {
  /// Calendar date (`yyyy-MM-dd`) of the furthest scheduled day (`today + 6`),
  /// used to detect when fewer than 3 days of alarms remain.
  final String lastScheduledDate;

  /// Latitude at the time notifications were scheduled (used for 20 km drift checks).
  final double latitude;

  /// Longitude at the time notifications were scheduled (used for 20 km drift checks).
  final double longitude;

  /// Name of the effective `CalculationMethod` used (e.g., `'egyptian'`),
  /// so changing method or country invalidates the old schedule.
  final String effectiveMethodName;

  /// IANA timezone identifier active during scheduling (e.g., `'Africa/Cairo'`),
  /// so traveling across timezones forces a reschedule.
  final String timezone;

  /// Whether prayer notifications were enabled in this scheduled batch.
  final bool prayersEnabled;

  /// Whether morning/evening Azkar notifications were enabled in this scheduled batch.
  final bool azkarEnabled;

  /// User-configured Hijri calendar day offset (`-2..+2`) active during scheduling,
  /// so changing Hijri offset invalidates Ramadan Isha schedules when applicable.
  final int hijriOffset;

  /// Name of the active [PrayerNotificationSound] enum used for prayer alarms,
  /// so switching sound options invalidates the old channel schedule.
  final String prayerSoundName;

  const ScheduleFingerprint({
    required this.lastScheduledDate,
    required this.latitude,
    required this.longitude,
    required this.effectiveMethodName,
    required this.timezone,
    required this.prayersEnabled,
    required this.azkarEnabled,
    this.hijriOffset = 0,
    this.prayerSoundName = 'systemDefault',
  });

  /// Formats a local calendar [date] as a zero-padded `yyyy-MM-dd` string for safe ISO parsing.
  static String formatCalendarDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0'); // 4-digit calendar year.
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Serializes this fingerprint to a JSON-encodable map for disk persistence in `CacheService`.
  Map<String, dynamic> toJson() => {
    'lastScheduledDate': lastScheduledDate,
    'latitude': latitude,
    'longitude': longitude,
    'effectiveMethodName': effectiveMethodName,
    'timezone': timezone,
    'prayersEnabled': prayersEnabled,
    'azkarEnabled': azkarEnabled,
    'hijriOffset': hijriOffset,
    'prayerSoundName': prayerSoundName,
  };

  /// Safely parses a decoded [json] map into [ScheduleFingerprint], returning `null` if malformed.
  static ScheduleFingerprint? tryFromJson(Map<String, dynamic> json) {
    // Extract each raw JSON field before validating its runtime type.
    final lastDate = json['lastScheduledDate']; // Expected String (`yyyy-MM-dd`).
    final lat = json['latitude']; // Expected num latitude.
    final lng = json['longitude']; // Expected num longitude.
    final method = json['effectiveMethodName']; // Expected String enum name.
    final tz = json['timezone']; // Expected String IANA timezone ID.
    final prayers = json['prayersEnabled']; // Expected bool prayer toggle state.
    final azkar = json['azkarEnabled']; // Expected bool Azkar toggle state.
    final offset = json['hijriOffset']; // Expected int Hijri day offset (-2..+2).
    final rawSound = json['prayerSoundName']; // Optional String for backward compatibility.

    // Reject the payload cleanly if any expected field is missing or has the wrong type.
    if (lastDate is! String ||
        lat is! num ||
        lng is! num ||
        method is! String ||
        tz is! String ||
        prayers is! bool ||
        azkar is! bool ||
        offset is! int ||
        (rawSound != null && rawSound is! String)) {
      return null;
    }

    // Build the validated fingerprint with normalized double coordinates.
    return ScheduleFingerprint(
      lastScheduledDate: lastDate,
      latitude: lat.toDouble(),
      longitude: lng.toDouble(),
      effectiveMethodName: method,
      timezone: tz,
      prayersEnabled: prayers,
      azkarEnabled: azkar,
      hijriOffset: offset,
      prayerSoundName: (rawSound as String?) ?? PrayerNotificationSound.systemDefault.name,
    );
  }

  /// Returns `true` when the existing OS schedule still matches the current
  /// location, method, timezone, toggles, Hijri offset, and has 3..7 calendar days remaining.
  bool isStillValid({
    required DateTime now,
    required String effectiveMethodName,
    required String timezone,
    required bool prayersEnabled,
    required bool azkarEnabled,
    required double distanceMeters, // Precomputed distance in meters between scheduled and current coordinates.
    int hijriOffset = 0, // Current Hijri day offset (-2..+2) to compare against cache.
    String prayerSoundName = 'systemDefault', // Current prayer notification sound enum name.
  }) {
    // Invalidate immediately if location drifted >= 20 km or any schedule setting changed.
    if (distanceMeters >= 20000) return false;
    if (this.effectiveMethodName != effectiveMethodName) return false;
    if (this.timezone != timezone) return false;
    if (this.prayersEnabled != prayersEnabled) return false;
    if (this.azkarEnabled != azkarEnabled) return false;
    if (this.hijriOffset != hijriOffset) return false;
    // Prayer notification sound only affects prayer alarms; Azkar alarms always use systemDefault.
    if (prayersEnabled && this.prayerSoundName != prayerSoundName) return false;

    // Parse the saved calendar date string; bail out if unparseable.
    final parsedLastDate = DateTime.tryParse(lastScheduledDate); // Local midnight of the last scheduled day.
    if (parsedLastDate == null) return false;

    // Normalize both dates to UTC midnight so 23h/25h DST days never skew the day difference.
    final lastUtc = DateTime.utc(parsedLastDate.year, parsedLastDate.month, parsedLastDate.day);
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
    hijriOffset,
    prayerSoundName,
  ];
}
