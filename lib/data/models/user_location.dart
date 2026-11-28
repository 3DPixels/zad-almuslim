import 'package:equatable/equatable.dart';

/// Indicates how the active [UserLocation] was obtained.
enum LocationSource {
  gps, // Freshly resolved from live device GPS + reverse geocoding in this session.
  cachedGps, // Loaded from disk cache on startup while waiting for (or if unable to get) live GPS.
  manual; // Explicitly chosen by the user from the manual city/country list (skips GPS on launch).

  /// Parses a stored string into a [LocationSource], defaulting to [cachedGps]
  /// for backwards compatibility with older cached entries.
  static LocationSource fromStorage(String? value) {
    for (final source in LocationSource.values) {
      if (source.name == value) {
        return source;
      }
    }
    return LocationSource.cachedGps;
  }
}

/// Typed representation of the user's resolved or manually chosen location.
class UserLocation extends Equatable {
  /// Geographic latitude in degrees used for astronomical prayer calculations and distance checks.
  final double latitude;

  /// Geographic longitude in degrees used for astronomical prayer calculations and distance checks.
  final double longitude;

  /// Display city name shown in the home card and settings (e.g., 'القاهرة').
  final String city;

  /// Display country name shown in the home card and used as fallback for calculation method lookup.
  final String country;

  /// ISO 3166-1 alpha-2 country code (e.g., 'EG', 'SA') from reverse geocoding or preset data;
  /// nullable for backwards compatibility with older cached entries that didn't store it.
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
    bool clearCountryCode = false,
    LocationSource? source,
  }) {
    return UserLocation(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      city: city ?? this.city,
      country: country ?? this.country,
      countryCode: clearCountryCode ? null : (countryCode ?? this.countryCode),
      source: source ?? this.source,
    );
  }

  @override
  List<Object?> get props => [
    latitude,
    longitude,
    city,
    country,
    countryCode,
    source,
  ];
}
