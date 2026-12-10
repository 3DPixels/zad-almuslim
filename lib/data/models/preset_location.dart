import 'package:equatable/equatable.dart';

class PresetCity extends Equatable {
  final String nameAr;
  final String nameEn;
  final double latitude;
  final double longitude;
  final List<String> aliases;

  const PresetCity({
    required this.nameAr, // Arabic display name for this city.
    required this.nameEn, // English display/search name for this city.
    required this.latitude, // City latitude coordinate used for prayer calculations.
    required this.longitude, // City longitude coordinate used for prayer calculations.
    this.aliases = const [], // Optional alternate names/governorates matched during search.
  });

  @override
  List<Object?> get props => [nameAr, nameEn, latitude, longitude, aliases];
}

class PresetCountry extends Equatable {
  final String code;
  final String nameAr;
  final String nameEn;
  final List<PresetCity> cities;
  final List<String> aliases;

  const PresetCountry({
    required this.code, // ISO 3166-1 alpha-2 country code forwarded to AdhanService.
    required this.nameAr, // Arabic display name for this country.
    required this.nameEn, // English display/search name for this country.
    required this.cities, // List of preset cities belonging to this country.
    this.aliases = const [], // Optional alternate country names/abbreviations matched during search.
  });

  @override
  List<Object?> get props => [code, nameAr, nameEn, cities, aliases];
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
