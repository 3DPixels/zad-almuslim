import 'package:flutter_test/flutter_test.dart';
import 'package:project_azkar/data/repos/preset_locations_repo.dart';

void main() {
  test('all preset countries and cities have valid ISO codes and coordinates', () {
    expect(PresetLocationsRepo.countries.length, greaterThanOrEqualTo(75));

    final isoRegex = RegExp(r'^[A-Z]{2}$');
    final seenCodes = <String>{};

    for (final country in PresetLocationsRepo.countries) {
      expect(
        isoRegex.hasMatch(country.code),
        isTrue,
        reason: 'Invalid ISO code: ${country.code}',
      );
      expect(
        seenCodes.add(country.code),
        isTrue,
        reason: 'Duplicate ISO code: ${country.code}',
      );
      expect(country.nameAr.trim(), isNotEmpty);
      expect(country.nameEn.trim(), isNotEmpty);
      expect(country.cities, isNotEmpty);

      for (final city in country.cities) {
        expect(city.nameAr.trim(), isNotEmpty);
        expect(city.nameEn.trim(), isNotEmpty);
        expect(city.latitude, inInclusiveRange(-90.0, 90.0));
        expect(city.longitude, inInclusiveRange(-180.0, 180.0));
      }
    }
  });

  test('worldwide coverage includes all major regions', () {
    final codes = PresetLocationsRepo.countries.map((c) => c.code).toSet();
    expect(
      codes,
      containsAll(['EG', 'SA', 'TR', 'PK', 'ID', 'GB', 'FR', 'US', 'NG', 'AU']),
    );
  });

  test('search matches Arabic without hamza, English, and ISO codes', () {
    expect(PresetLocationsRepo.search('').isEmpty, isTrue);

    final uaeMatches = PresetLocationsRepo.search('امارات');
    expect(uaeMatches.any((m) => m.country.code == 'AE'), isTrue);

    final alexMatches = PresetLocationsRepo.search('اسكندريه');
    expect(alexMatches.any((m) => m.city.nameEn == 'Alexandria'), isTrue);

    final londonMatches = PresetLocationsRepo.search('london');
    expect(londonMatches.any((m) => m.country.code == 'GB'), isTrue);

    final tokyoMatches = PresetLocationsRepo.search('طوكيو');
    expect(tokyoMatches.any((m) => m.country.code == 'JP'), isTrue);

    final codeMatches = PresetLocationsRepo.search('us');
    expect(codeMatches.any((m) => m.country.code == 'US'), isTrue);
  });
}
