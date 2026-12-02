import 'package:adhan/adhan.dart';

import '../extensions/date_time_extensions.dart';

/// Encapsulates local astronomical prayer time calculation, country-to-method
/// resolution, high-latitude adjustments, Ramadan Umm al-Qura Isha offset, and Arabic method labels.
class AdhanService {
  /// Validates a strict two-letter uppercase ISO 3166-1 alpha-2 country code.
  static final RegExp _isoCodeRegex = RegExp(r'^[A-Z]{2}$');

  /// Determines the default [CalculationMethod] for an ISO 3166-1 alpha-2 [countryCode].
  ///
  /// Defaults to [CalculationMethod.muslim_world_league] when [countryCode] is
  /// `null` (e.g., offline GPS before geocoding) or belongs to Europe/Africa/Oceania/etc.
  static CalculationMethod getAutoMethodForCountry(String? countryCode) {
    final code = countryCode?.trim().toUpperCase();
    if (code == null || !_isoCodeRegex.hasMatch(code)) {
      return CalculationMethod.muslim_world_league;
    }

    // Map each ISO-2 country code to its regional religious authority's calculation method.
    return switch (code) {
      'EG' || 'SD' || 'LY' || 'SY' || 'LB' || 'PS' || 'IQ' || 'JO' => CalculationMethod.egyptian,
      'SA' || 'YE' || 'BH' || 'OM' => CalculationMethod.umm_al_qura,
      'AE' => CalculationMethod.dubai,
      'QA' => CalculationMethod.qatar,
      'KW' => CalculationMethod.kuwait,
      'TR' => CalculationMethod.turkey,
      'PK' || 'AF' || 'IN' || 'BD' || 'LK' || 'NP' => CalculationMethod.karachi,
      'SG' || 'MY' || 'ID' || 'BN' => CalculationMethod.singapore,
      'US' || 'CA' => CalculationMethod.north_america,
      'IR' => CalculationMethod.tehran,
      _ => CalculationMethod.muslim_world_league,
    };
  }

  /// Formats a [CalculationMethod] enum value into its Arabic display label for the UI.
  static String getCalcMethodName(CalculationMethod method) {
    return switch (method) {
      CalculationMethod.egyptian => 'الهيئة العامة المصرية للمساحة',
      CalculationMethod.umm_al_qura => 'جامعة أم القرى',
      CalculationMethod.dubai => 'دبي (الإمارات)',
      CalculationMethod.qatar => 'قطر',
      CalculationMethod.kuwait => 'الكويت',
      CalculationMethod.turkey => 'رئاسة الشؤون الدينية التركية',
      CalculationMethod.karachi => 'جامعة العلوم الإسلامية بكراتشي',
      CalculationMethod.singapore => 'سنغافورة',
      CalculationMethod.north_america => 'ISNA (أمريكا الشمالية)',
      CalculationMethod.muslim_world_league => 'رابطة العالم الإسلامي',
      CalculationMethod.moon_sighting_committee => 'لجنة رؤية الهلال',
      CalculationMethod.tehran => 'جامعة طهران',
      CalculationMethod.other => 'أخرى',
    };
  }

  /// Builds [CalculationParameters] from [selectedMethod] (or auto-detected via [countryCode]),
  /// applies [HighLatitudeRule] based on [lat], and applies Ramadan +30m Isha for Umm al-Qura.
  CalculationParameters _getCalculationRules({
    required double
    lat, // Location latitude used to check whether high-latitude twilight bounds apply.
    required DateTime date, // Target calendar date used to check whether Ramadan applies.
    String? countryCode, // Optional, null (Auto mode).
    CalculationMethod? selectedMethod, // User-chosen calculation method override, or null for Auto.
    int hijriOffset = 0, // Signed Hijri day offset (-2..+2) affecting Ramadan boundary detection.
  }) {
    // 1. Resolve either the user's explicit override or the country's default method.
    final method = selectedMethod ?? getAutoMethodForCountry(countryCode);
    final params = method.getParameters(); // Sun angles & minute offsets for the chosen method.

    // 2. Above 48° latitude (e.g., UK, Northern Europe, Canada), summer twilight can persist all night;
    // seventh_of_the_night prevents Fajr/Isha from becoming undefined or collapsing toward midnight.
    params.highLatitudeRule = lat.abs() >= 48.0
        ? HighLatitudeRule.seventh_of_the_night
        : HighLatitudeRule.middle_of_the_night;

    // 3. Saudi Arabia's Umm al-Qura calendar officially shifts Isha from Maghrib + 90m to + 120m in Ramadan.
    if (method == CalculationMethod.umm_al_qura && date.isRamadan(offsetDays: hijriOffset)) {
      params.adjustments = PrayerAdjustments(isha: 30);
    }

    return params;
  }

  /// Calculates local [PrayerTimes] for [date] at coordinates ([lat], [lng]).
  PrayerTimes getPrayersForDate(
    double lat,
    double lng,
    DateTime date, {
    String? countryCode, // Used for Auto mode when selectedMethod is null.
    CalculationMethod? selectedMethod, // Optional explicit method override; null uses Auto mode.
    int hijriOffset = 0, // Signed Hijri day offset for Ramadan Umm al-Qura Isha adjustment.
  }) {
    final coordinates = Coordinates(lat, lng);
    final params = _getCalculationRules(
      lat: lat,
      date: date,
      countryCode: countryCode,
      selectedMethod: selectedMethod,
      hijriOffset: hijriOffset,
    );
    return PrayerTimes(coordinates, DateComponents.from(date), params);
  }
}
