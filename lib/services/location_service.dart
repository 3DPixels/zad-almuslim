import 'dart:ui';

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

/// Wraps [Geolocator] and [Geocoding] platform calls with timeouts and safe error handling.
class LocationService {
  /// Lazily created [Geocoding] instance so platform channels aren't touched until needed.
  Geocoding? _geocoding;

  /// Lazily creates and returns the shared [Geocoding] instance so platform channels stay untouched until needed.
  ///
  /// Called internally by [getPlacemark].
  Geocoding get _geocoder => _geocoding ??= Geocoding();

  /// Checks whether the device's OS Location Service (GPS / network location) is currently enabled.
  ///
  /// Called by [PrayerTimesCubit._fetchGpsLocation] and [PrayerTimesCubit.onAppResumed].
  Future<bool> isServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  /// Quietly checks the current app location permission without prompting the user.
  ///
  /// Called by [PrayerTimesCubit.initialize], [PrayerTimesCubit._fetchGpsLocation], and
  /// [PrayerTimesCubit.onAppResumed].
  Future<LocationPermission> checkPermission() async {
    return await Geolocator.checkPermission();
  }

  /// Prompts the user with the OS runtime location permission dialog.
  ///
  /// Called by [PrayerTimesCubit._fetchGpsLocation] only when permission is `LocationPermission.denied`.
  Future<LocationPermission> requestPermission() async {
    return await Geolocator.requestPermission();
  }

  /// Fetches the OS's last cached [Position] with a 3-second timeout, returning `null` on failure.
  ///
  /// Called internally by [getCurrentPosition] as a fallback when a fresh GPS fix times out.
  Future<Position?> _getLastKnownPosition() async {
    try {
      return await Geolocator.getLastKnownPosition().timeout(
        const Duration(seconds: 3),
        onTimeout: () => null,
      );
    } catch (_) {
      return null;
    }
  }

  /// Fetches the current GPS [Position] at medium accuracy (10–12s timeout), falling back to
  /// [_getLastKnownPosition] if live acquisition fails or times out.
  ///
  /// Called by [PrayerTimesCubit._fetchGpsLocation] during cold start, pull-to-refresh, or GPS recovery.
  Future<Position?> getCurrentPosition() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      ).timeout(const Duration(seconds: 12));
    } catch (_) {
      return await _getLastKnownPosition();
    }
  }

  /// Reverse-geocodes [lat]/[lng] into an Arabic [Placemark] with a 6-second timeout, or `null` offline.
  ///
  /// Called by [PrayerTimesCubit._fetchGpsLocation] right after [getCurrentPosition] succeeds.
  Future<Placemark?> getPlacemark(double lat, double lng) async {
    try {
      final placemarks = await _geocoder
          .placemarkFromCoordinates(lat, lng, locale: const Locale('ar'))
          .timeout(const Duration(seconds: 6));
      return placemarks.isNotEmpty ? placemarks.first : null;
    } catch (_) {
      return null;
    }
  }
}
