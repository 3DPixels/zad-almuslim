import 'dart:ui';

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

/// Wraps [Geolocator] and [Geocoding] platform calls with timeouts and safe error handling.
class LocationService {
  /// Lazily created [Geocoding] instance so platform channels aren't touched until needed.
  Geocoding? _geocoding;

  /// Returns the shared [Geocoding] instance, creating it on first reverse-geocode call.
  Geocoding get _geocoder => _geocoding ??= Geocoding();

  Future<bool> isServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  Future<LocationPermission> checkPermission() async {
    return await Geolocator.checkPermission();
  }

  Future<LocationPermission> requestPermission() async {
    return await Geolocator.requestPermission();
  }

  Future<Position?> getLastKnownPosition() async {
    try {
      return await Geolocator.getLastKnownPosition().timeout(
        const Duration(seconds: 3),
        onTimeout: () => null,
      );
    } catch (_) {
      return null;
    }
  }

  Future<Position?> getCurrentPosition() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      ).timeout(const Duration(seconds: 12));
    } catch (_) {
      return await getLastKnownPosition();
    }
  }

  /// Reverse-geocodes [lat]/[lng] into an Arabic [Placemark] with a 6-second timeout, or `null` offline.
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
