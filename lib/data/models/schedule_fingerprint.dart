import 'package:equatable/equatable.dart';

import '../../utils/enums.dart';

/// Captures the parameters of the last scheduled notification batch so
/// redundant re-scheduling can be skipped when nothing relevant changed.
class ScheduleFingerprint extends Equatable {
  /// Calendar date (`yyyy-MM-dd`) of the furthest scheduled day (`today + 6`).
  final String lastScheduledDate;

  /// Latitude used when this batch was scheduled.
  final double latitude;

  /// Longitude used when this batch was scheduled.
  final double longitude;

  /// Name of the effective `CalculationMethod` used (e.g., `'egyptian'`).
  final String effectiveMethodName;

  /// IANA timezone identifier active during scheduling (e.g., `'Africa/Cairo'`).
  final String timezone;

  /// Whether prayer notifications were enabled in this batch.
  final bool prayersEnabled;

  /// Whether morning/evening Azkar notifications were enabled in this batch.
  final bool azkarEnabled;

  /// Signed Hijri calendar day offset (`-2..+2`) active during scheduling.
  final int hijriOffset;

  /// Name of the active [NotificationBehaviour] enum used for prayer alarms.
  final String notificationBehaviourName;

  /// Name of the active [AdhanReciter] enum used for custom Adhan prayer alarms.
  final String adhanReciterName;

  const ScheduleFingerprint({
    required this.lastScheduledDate,
    required this.latitude,
    required this.longitude,
    required this.effectiveMethodName,
    required this.timezone,
    required this.prayersEnabled,
    required this.azkarEnabled,
    this.hijriOffset = 0,
    this.notificationBehaviourName = 'systemDefault',
    this.adhanReciterName = 'naserAlQattamy',
  });

  /// Formats [date] as a zero-padded `yyyy-MM-dd` calendar date string.
  static String formatCalendarDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Serializes this fingerprint to a JSON-encodable map.
  Map<String, dynamic> toJson() => {
    'lastScheduledDate': lastScheduledDate,
    'latitude': latitude,
    'longitude': longitude,
    'effectiveMethodName': effectiveMethodName,
    'timezone': timezone,
    'prayersEnabled': prayersEnabled,
    'azkarEnabled': azkarEnabled,
    'hijriOffset': hijriOffset,
    'notificationBehaviourName': notificationBehaviourName,
    'adhanReciterName': adhanReciterName,
  };

  /// Parses [json] into a [ScheduleFingerprint], returning `null` if malformed or legacy.
  static ScheduleFingerprint? tryFromJson(Map<String, dynamic> json) {
    final lastDate = json['lastScheduledDate'];
    final lat = json['latitude'];
    final lng = json['longitude'];
    final method = json['effectiveMethodName'];
    final tz = json['timezone'];
    final prayers = json['prayersEnabled'];
    final azkar = json['azkarEnabled'];
    final offset = json['hijriOffset'];
    // LEGACY MIGRATION: Pre-v2.4 fingerprints used `prayerSoundName` without `adhanReciterName`.
    // Requiring both new keys returns `null` for legacy payloads so the scheduler rebuilds alarms
    // onto the new per-reciter channels automatically.
    final rawBehaviour = json['notificationBehaviourName'];
    final rawReciter = json['adhanReciterName'];

    if (lastDate is! String ||
        lat is! num ||
        lng is! num ||
        method is! String ||
        tz is! String ||
        prayers is! bool ||
        azkar is! bool ||
        offset is! int ||
        rawBehaviour is! String ||
        rawReciter is! String) {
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
      hijriOffset: offset,
      notificationBehaviourName: rawBehaviour,
      adhanReciterName: rawReciter,
    );
  }

  /// Returns `true` when the saved batch still matches all current parameters
  /// and has 3..7 calendar days remaining.
  bool isStillValid({
    required DateTime now,
    required String effectiveMethodName,
    required String timezone,
    required bool prayersEnabled,
    required bool azkarEnabled,
    required double distanceMeters,
    int hijriOffset = 0,
    String notificationBehaviourName = 'systemDefault',
    String adhanReciterName = 'naserAlQattamy',
  }) {
    if (distanceMeters >= 20000) return false;
    if (this.effectiveMethodName != effectiveMethodName) return false;
    if (this.timezone != timezone) return false;
    if (this.prayersEnabled != prayersEnabled) return false;
    if (this.azkarEnabled != azkarEnabled) return false;
    if (this.hijriOffset != hijriOffset) return false;
    if (prayersEnabled && this.notificationBehaviourName != notificationBehaviourName) {
      return false;
    }
    if (prayersEnabled &&
        notificationBehaviourName != NotificationBehaviour.systemDefault.name &&
        this.adhanReciterName != adhanReciterName) {
      return false;
    }

    final parsedLastDate = DateTime.tryParse(lastScheduledDate);
    if (parsedLastDate == null) return false;

    // Normalize to UTC midnight so DST 23h/25h days do not skew the day count.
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
    notificationBehaviourName,
    adhanReciterName,
  ];
}
