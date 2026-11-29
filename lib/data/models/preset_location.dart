import 'package:equatable/equatable.dart';

/// Offline preset city entry with display names and coordinates for manual location selection.
class PresetCity extends Equatable {
  /// Localized Arabic city name shown in UI and stored in [UserLocation.city].
  final String nameAr;

  /// English city name used as secondary subtitle and search target.
  final String nameEn;

  /// City center latitude in degrees (`-90.0` to `90.0`).
  final double latitude;

  /// City center longitude in degrees (`-180.0` to `180.0`).
  final double longitude;

  const PresetCity({
    required this.nameAr,
    required this.nameEn,
    required this.latitude,
    required this.longitude,
  });

  @override
  List<Object?> get props => [nameAr, nameEn, latitude, longitude];
}

/// Offline preset country grouping a list of major [PresetCity] entries under an ISO-2 code.
class PresetCountry extends Equatable {
  /// Two-letter uppercase ISO 3166-1 alpha-2 country code (e.g., `'EG'`, `'SA'`, `'GB'`).
  final String code;

  /// Localized Arabic country name shown in UI and stored in [UserLocation.country].
  final String nameAr;

  /// English country name used for bilingual search.
  final String nameEn;

  /// Major cities available for selection inside this country.
  final List<PresetCity> cities;

  const PresetCountry({
    required this.code,
    required this.nameAr,
    required this.nameEn,
    required this.cities,
  });

  @override
  List<Object?> get props => [code, nameAr, nameEn, cities];
}

/// Search result pairing a matching [city] with its parent [country].
class PresetLocationMatch extends Equatable {
  /// Parent country of the matched city (carries ISO [PresetCountry.code]).
  final PresetCountry country;

  /// Matched city entry (carries coordinates and display names).
  final PresetCity city;

  const PresetLocationMatch({required this.country, required this.city});

  @override
  List<Object?> get props => [country, city];
}
