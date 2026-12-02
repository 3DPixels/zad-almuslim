import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_azkar/extensions/date_time_extensions.dart';
import 'package:project_azkar/services/adhan_service.dart';

void main() {
  group('AdhanService.getAutoMethodForCountry', () {
    test('maps ISO-2 country codes accurately across all regions', () {
      const expected = {
        'EG': CalculationMethod.egyptian,
        'SD': CalculationMethod.egyptian,
        'LY': CalculationMethod.egyptian,
        'SY': CalculationMethod.egyptian,
        'LB': CalculationMethod.egyptian,
        'PS': CalculationMethod.egyptian,
        'IQ': CalculationMethod.egyptian,
        'JO': CalculationMethod.egyptian,
        'SA': CalculationMethod.umm_al_qura,
        'YE': CalculationMethod.umm_al_qura,
        'BH': CalculationMethod.umm_al_qura,
        'OM': CalculationMethod.umm_al_qura,
        'AE': CalculationMethod.dubai,
        'QA': CalculationMethod.qatar,
        'KW': CalculationMethod.kuwait,
        'TR': CalculationMethod.turkey,
        'PK': CalculationMethod.karachi,
        'AF': CalculationMethod.karachi,
        'IN': CalculationMethod.karachi,
        'BD': CalculationMethod.karachi,
        'LK': CalculationMethod.karachi,
        'NP': CalculationMethod.karachi,
        'SG': CalculationMethod.singapore,
        'MY': CalculationMethod.singapore,
        'ID': CalculationMethod.singapore,
        'BN': CalculationMethod.singapore,
        'US': CalculationMethod.north_america,
        'CA': CalculationMethod.north_america,
        'IR': CalculationMethod.tehran,
        'GB': CalculationMethod.muslim_world_league,
        'FR': CalculationMethod.muslim_world_league,
        'DE': CalculationMethod.muslim_world_league,
        'MA': CalculationMethod.muslim_world_league,
        'AU': CalculationMethod.muslim_world_league,
        'AT': CalculationMethod.muslim_world_league,
        'RU': CalculationMethod.muslim_world_league,
        'UA': CalculationMethod.muslim_world_league,
      };

      for (final entry in expected.entries) {
        expect(
          AdhanService.getAutoMethodForCountry(entry.key),
          entry.value,
          reason: 'ISO code ${entry.key} failed',
        );
      }
    });

    test('handles lowercase, whitespace, null, and invalid ISO codes safely', () {
      expect(AdhanService.getAutoMethodForCountry(' eg '), CalculationMethod.egyptian);
      expect(AdhanService.getAutoMethodForCountry(null), CalculationMethod.muslim_world_league);
      expect(AdhanService.getAutoMethodForCountry(''), CalculationMethod.muslim_world_league);
      expect(
        AdhanService.getAutoMethodForCountry('UNKNOWN'),
        CalculationMethod.muslim_world_league,
      );
    });
  });

  group('AdhanService.getMethodName & HighLatitudeRule', () {
    test('every CalculationMethod has a distinct Arabic label', () {
      for (final method in CalculationMethod.values) {
        final label = AdhanService.getCalcMethodName(method);
        expect(label.trim(), isNotEmpty);
        if (method != CalculationMethod.other) {
          expect(label, isNot('أخرى'));
        }
      }
      expect(
        AdhanService.getCalcMethodName(CalculationMethod.moon_sighting_committee),
        'لجنة رؤية الهلال',
      );
    });

    test('applies seventh_of_the_night at high latitudes (>= 48°)', () {
      final adhan = AdhanService();
      final londonPrayers = adhan.getPrayersForDate(
        51.5074,
        -0.1278,
        DateTime(2026, 6, 21),
        countryCode: 'GB',
      );
      final cairoPrayers = adhan.getPrayersForDate(
        30.0444,
        31.2357,
        DateTime(2026, 6, 21),
        countryCode: 'EG',
      );

      expect(
        londonPrayers.calculationParameters.highLatitudeRule,
        HighLatitudeRule.seventh_of_the_night,
      );
      expect(
        cairoPrayers.calculationParameters.highLatitudeRule,
        HighLatitudeRule.middle_of_the_night,
      );
    });

    test('applies +30 min Isha adjustment in Ramadan for umm_al_qura and respects hijriOffset', () {
      final adhan = AdhanService();

      // Locate 1 Ramadan 1447 dynamically
      late DateTime firstRamadan;
      for (int day = 15; day <= 21; day++) {
        final candidate = DateTime(2026, 2, day);
        final cal = candidate.toHijriCalendar();
        if (cal.hMonth == 9 && cal.hDay == 1) {
          firstRamadan = candidate;
          break;
        }
      }
      final dayBeforeRamadan = DateTime(
        firstRamadan.year,
        firstRamadan.month,
        firstRamadan.day - 1,
      );

      // 1. Outside Ramadan: Umm al-Qura Isha = Maghrib + 90m
      final beforeNormal = adhan.getPrayersForDate(
        21.4225,
        39.8262,
        dayBeforeRamadan,
        countryCode: 'SA',
      );
      expect(beforeNormal.isha.difference(beforeNormal.maghrib).inMinutes, 90);

      // 2. Inside Ramadan: Umm al-Qura Isha = Maghrib + 120m (+30 adjustment)
      final inRamadan = adhan.getPrayersForDate(21.4225, 39.8262, firstRamadan, countryCode: 'SA');
      expect(inRamadan.isha.difference(inRamadan.maghrib).inMinutes, 120);

      // 3. Shifting dayBeforeRamadan +1 enters Ramadan (+120m)
      final shiftedIntoRamadan = adhan.getPrayersForDate(
        21.4225,
        39.8262,
        dayBeforeRamadan,
        countryCode: 'SA',
        hijriOffset: 1,
      );
      expect(shiftedIntoRamadan.isha.difference(shiftedIntoRamadan.maghrib).inMinutes, 120);

      // 4. Other calculation methods (e.g., egyptian) do NOT get +30m adjustment
      final cairoRamadan = adhan.getPrayersForDate(
        30.0444,
        31.2357,
        firstRamadan,
        countryCode: 'EG',
      );
      expect(cairoRamadan.calculationParameters.adjustments.isha, 0);
    });
  });
}
