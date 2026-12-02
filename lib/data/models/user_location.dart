import 'package:equatable/equatable.dart';

/// Indicates how the active [UserLocation] was obtained.
enum LocationSource {
  gps,
  cachedGps,
  manual,

  /// Converts the stored [value] string back into a [LocationSource] enum constant,
  /// defaulting to [LocationSource.cachedGps] if an unrecognized name is encountered.
  // static LocationSource fromStorage(String value) {
  //   // Match against known enum names before falling back to cachedGps.
  //   for (final source in LocationSource.values) {
  //     if (source.name == value) {
  //       return source;
  //     }
  //   }
  //   return LocationSource.cachedGps;
  // }
}

/// Typed representation of the user's resolved or manually chosen location.
class UserLocation extends Equatable {
  /// Geographic latitude in degrees used for astronomical prayer calculations and distance checks.
  final double latitude;

  /// Geographic longitude in degrees used for astronomical prayer calculations and distance checks.
  final double longitude;

  /// Display city name shown in the home card and settings (e.g., `'القاهرة'`).
  final String city;

  /// Display country name shown in the home card and location picker.
  final String country;

  /// Optional ISO-2 code used by AdhanService to auto-pick calculation method.
  /// Comes from geocoding or preset data;
  /// `null` when live GPS succeeds offline without geocoding or nearby cache.
  final String? countryCode;

  /// Tracks whether this location came from live GPS, disk cache, or manual selection.
  final LocationSource source;

  const UserLocation({
    required this.latitude,
    required this.longitude,
    required this.city,
    required this.country,
    this.countryCode,
    required this.source,
  });

  UserLocation copyWith({
    double? latitude,
    double? longitude,
    String? city,
    String? country,
    String? countryCode,
    LocationSource? source,
  }) {
    return UserLocation(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      city: city ?? this.city,
      country: country ?? this.country,
      countryCode: countryCode ?? this.countryCode,
      source: source ?? this.source,
    );
  }

  @override
  List<Object?> get props => [latitude, longitude, city, country, countryCode, source];
}
