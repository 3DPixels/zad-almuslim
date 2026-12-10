import 'package:flutter_test/flutter_test.dart';
import 'package:project_azkar/data/models/preset_location.dart';
import 'package:project_azkar/data/repos/preset_locations_repo.dart';
import 'package:project_azkar/services/adhan_service.dart';

void main() {
  test('all preset countries and cities have valid ISO codes, unique names, and valid coordinates', () {
    expect(PresetLocationsRepo.countries.length, greaterThanOrEqualTo(150));

    final isoRegex = RegExp(r'^[A-Z]{2}$');
    final asciiRegex = RegExp(r'^[\x20-\x7E]+$');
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
      expect(asciiRegex.hasMatch(country.nameEn), isTrue, reason: 'Non-ASCII country: ${country.nameEn}');
      expect(country.cities, isNotEmpty);

      final seenCitiesAr = <String>{};
      final seenCitiesEn = <String>{};

      for (final city in country.cities) {
        expect(city.nameAr.trim(), isNotEmpty);
        expect(city.nameEn.trim(), isNotEmpty);
        expect(
          asciiRegex.hasMatch(city.nameEn),
          isTrue,
          reason: 'Non-ASCII city in ${country.code}: ${city.nameEn}',
        );
        expect(
          seenCitiesAr.add(city.nameAr),
          isTrue,
          reason: 'Duplicate Arabic city in ${country.code}: ${city.nameAr}',
        );
        expect(
          seenCitiesEn.add(city.nameEn.toLowerCase()),
          isTrue,
          reason: 'Duplicate English city in ${country.code}: ${city.nameEn}',
        );
        expect(city.latitude, inInclusiveRange(-90.0, 90.0));
        expect(city.longitude, inInclusiveRange(-180.0, 180.0));
        expect(
          city.latitude == 0.0 && city.longitude == 0.0,
          isFalse,
          reason: 'Zero coordinate in ${country.code}: ${city.nameEn}',
        );
      }
    }
  });

  test('worldwide coverage includes all major regions, newly added countries, and national capitals', () {
    final byCode = {for (final c in PresetLocationsRepo.countries) c.code: c};
    expect(
      byCode.keys,
      containsAll([
        'EG', 'SA', 'TR', 'PK', 'ID', 'GB', 'FR', 'US', 'NG', 'AU',
        'ME', 'HR', 'SK', 'SI', 'BY', 'IS', 'MT', 'LU',
        'TW', 'HK', 'MM', 'KH', 'MN', 'AM',
        'SL', 'BF', 'GW', 'BJ', 'MZ', 'TG', 'MU', 'CD',
        'SR', 'GY', 'TT', 'EC', 'PY', 'FJ',
      ]),
    );

    // Previously missing national capitals and 7th UAE emirate
    expect(byCode['ZA']!.cities.any((c) => c.nameEn == 'Pretoria'), isTrue);
    expect(byCode['ZA']!.cities.any((c) => c.nameEn == 'Bloemfontein'), isTrue);
    expect(byCode['TZ']!.cities.any((c) => c.nameEn == 'Dodoma'), isTrue);
    expect(byCode['CI']!.cities.any((c) => c.nameEn == 'Yamoussoukro'), isTrue);
    expect(byCode['AE']!.cities.any((c) => c.nameEn == 'Umm Al Quwain'), isTrue);
  });

  test('Egypt covers all 27 governorates, Beni Suef, and aliased Greater Cairo/Delta suburbs', () {
    final egypt = PresetLocationsRepo.countries.firstWhere((c) => c.code == 'EG');
    expect(egypt.cities.length, 38);

    // Both ي and ى spellings match Beni Suef
    for (final q in ['بنى سويف', 'بني سويف', 'beni suef']) {
      final matches = PresetLocationsRepo.search(q);
      expect(
        matches.any((m) => m.country.code == 'EG' && m.city.nameEn == 'Beni Suef'),
        isTrue,
        reason: 'Expected query "$q" to match Beni Suef',
      );
    }

    // Searching by governorate names & pruned <= 2 min major suburbs resolves cleanly
    final expectedMatches = {
      'البحيرة': 'Damanhur',
      'الشرقية': 'Zagazig',
      'الدقهلية': 'Mansoura',
      'الغربية': 'Tanta',
      'المنوفية': 'Shibin El Kom',
      'القليوبية': 'Benha',
      'الوادي الجديد': 'Kharga',
      'شمال سيناء': 'Arish',
      'جنوب سيناء': 'El Tor',
      'البحر الأحمر': 'Hurghada',
      'مطروح': 'Mersa Matrouh',
      'شبرا الخيمة': 'Cairo',
      'القاهرة الجديدة': 'Cairo',
      'حلوان': 'Cairo',
      '6 أكتوبر': 'Giza',
      'المحلة الكبرى': 'Tanta',
    };
    for (final entry in expectedMatches.entries) {
      final matches = PresetLocationsRepo.search(entry.key);
      expect(
        matches.any((m) => m.country.code == 'EG' && m.city.nameEn == entry.value),
        isTrue,
        reason: 'Expected "${entry.key}" to match ${entry.value}',
      );
    }
  });

  test('search matches Arabic/English names and aliases without ISO code matching', () {
    expect(PresetLocationsRepo.search('').isEmpty, isTrue);

    expect(PresetLocationsRepo.search('امارات').any((m) => m.country.code == 'AE'), isTrue);
    expect(PresetLocationsRepo.search('اسكندريه').any((m) => m.city.nameEn == 'Alexandria'), isTrue);
    expect(PresetLocationsRepo.search('london').any((m) => m.country.code == 'GB'), isTrue);
    expect(PresetLocationsRepo.search('طوكيو').any((m) => m.country.code == 'JP'), isTrue);

    // ISO-2 country codes are not matched as standalone queries
    expect(PresetLocationsRepo.search('kw').any((m) => m.country.code == 'KW'), isFalse);

    // Alias-backed spacing, punctuation, Islamic spellings, and pruned major suburbs
    expect(PresetLocationsRepo.search('أبوظبي').any((m) => m.city.nameEn == 'Abu Dhabi'), isTrue);
    expect(PresetLocationsRepo.search('أبو ظبي').any((m) => m.city.nameEn == 'Abu Dhabi'), isTrue);
    expect(PresetLocationsRepo.search('كوالا لمبور').any((m) => m.city.nameEn == 'Kuala Lumpur'), isTrue);
    expect(PresetLocationsRepo.search('Washington DC').any((m) => m.city.nameEn == 'Washington, D.C.'), isTrue);
    expect(PresetLocationsRepo.search('Ndjamena').any((m) => m.city.nameEn == "N'Djamena"), isTrue);
    expect(PresetLocationsRepo.search('mecca').any((m) => m.city.nameEn == 'Makkah'), isTrue);
    expect(PresetLocationsRepo.search('medina').any((m) => m.city.nameEn == 'Madinah'), isTrue);
    expect(PresetLocationsRepo.search('fayoum').any((m) => m.city.nameEn == 'Faiyum'), isTrue);
    expect(PresetLocationsRepo.search('الهفوف').any((m) => m.country.code == 'SA'), isTrue);
    expect(PresetLocationsRepo.search('الظهران').any((m) => m.city.nameEn == 'Al Khobar'), isTrue);
    expect(PresetLocationsRepo.search('dearborn').any((m) => m.city.nameEn == 'Detroit'), isTrue);
    expect(PresetLocationsRepo.search('bradford').any((m) => m.city.nameEn == 'Leeds'), isTrue);
    expect(PresetLocationsRepo.search('uk').any((m) => m.country.code == 'GB'), isTrue);
    expect(PresetLocationsRepo.search('كوت ديفوار').any((m) => m.country.code == 'CI'), isTrue);
    expect(PresetLocationsRepo.search('هنغاريا').any((m) => m.country.code == 'HU'), isTrue);
    expect(PresetLocationsRepo.search('chattogram').any((m) => m.city.nameEn == 'Chittagong'), isTrue);
  });

  test('corrected city coordinates point accurately to city centers', () {
    PresetCity findCity(String code, String nameEn) => PresetLocationsRepo.countries
        .firstWhere((c) => c.code == code)
        .cities
        .firstWhere((city) => city.nameEn == nameEn);

    final davao = findCity('PH', 'Davao');
    expect(davao.latitude, closeTo(7.0662, 0.02));
    expect(davao.longitude, closeTo(125.6094, 0.02));

    final conakry = findCity('GN', 'Conakry');
    expect(conakry.latitude, closeTo(9.5092, 0.02));
    expect(conakry.longitude, closeTo(-13.7122, 0.02));

    final yanbu = findCity('SA', 'Yanbu');
    expect(yanbu.latitude, closeTo(24.0894, 0.02));
    expect(yanbu.longitude, closeTo(38.0619, 0.02));

    final alAin = findCity('AE', 'Al Ain');
    expect(alAin.latitude, closeTo(24.2075, 0.02));
    expect(alAin.longitude, closeTo(55.7447, 0.02));

    final ajman = findCity('AE', 'Ajman');
    expect(ajman.latitude, closeTo(25.4136, 0.02));
    expect(ajman.longitude, closeTo(55.4456, 0.02));

    final khobar = findCity('SA', 'Al Khobar');
    expect(khobar.latitude, closeTo(26.2794, 0.02));
    expect(khobar.longitude, closeTo(50.2083, 0.02));

    final khartoum = findCity('SD', 'Khartoum');
    expect(khartoum.latitude, closeTo(15.6031, 0.02));
    expect(khartoum.longitude, closeTo(32.5267, 0.02));

    final abuja = findCity('NG', 'Abuja');
    expect(abuja.latitude, closeTo(9.0579, 0.02));
    expect(abuja.longitude, closeTo(7.4951, 0.02));

    final dar = findCity('TZ', 'Dar es Salaam');
    expect(dar.latitude, closeTo(-6.8161, 0.02));
    expect(dar.longitude, closeTo(39.2803, 0.02));
  });

  test('AdhanService computes valid prayer times across every catalog city year-round', () {
    final adhan = AdhanService();
    final testDates = [
      DateTime(2026, 3, 20),
      DateTime(2026, 6, 20),
      DateTime(2026, 6, 21),
      DateTime(2026, 6, 22),
      DateTime(2026, 9, 22),
      DateTime(2026, 12, 20),
      DateTime(2026, 12, 21),
      DateTime(2026, 12, 22),
    ];
    final failures = <String>[];

    for (final country in PresetLocationsRepo.countries) {
      for (final city in country.cities) {
        for (final date in testDates) {
          try {
            final prayers = adhan.getPrayersForDate(
              city.latitude,
              city.longitude,
              date,
              countryCode: country.code,
            );
            if (!(prayers.fajr.isBefore(prayers.sunrise) &&
                prayers.sunrise.isBefore(prayers.dhuhr) &&
                prayers.dhuhr.isBefore(prayers.asr) &&
                prayers.asr.isBefore(prayers.maghrib) &&
                prayers.maghrib.isBefore(prayers.isha))) {
              failures.add('${country.code}/${city.nameEn} (${city.latitude}) on $date: out of order');
            }
          } catch (e) {
            failures.add('${country.code}/${city.nameEn} (${city.latitude}) on $date: $e');
          }
        }
      }
    }
    expect(failures, isEmpty, reason: failures.join('\n'));
  });

  test('findNearestCity matches nearby coordinates and respects maxDistanceKm', () {
    // Near Cairo (~5 km)
    final cairoMatch = PresetLocationsRepo.findNearestCity(30.08, 31.26);
    expect(cairoMatch, isNotNull);
    expect(cairoMatch!.city.nameEn, 'Cairo');
    expect(cairoMatch.country.code, 'EG');

    // Near Alexandria (~6 km)
    final alexMatch = PresetLocationsRepo.findNearestCity(31.24, 29.96);
    expect(alexMatch, isNotNull);
    expect(alexMatch!.city.nameEn, 'Alexandria');
    expect(alexMatch.country.code, 'EG');

    // Remote ocean coordinates (0, 0) return null
    expect(PresetLocationsRepo.findNearestCity(0.0, 0.0), isNull);

    // Respects tighter maxDistanceKm cutoff (~13 km from Cairo center)
    expect(PresetLocationsRepo.findNearestCity(30.15, 31.30, maxDistanceKm: 5.0), isNull);
  });
}
