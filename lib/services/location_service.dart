import 'dart:ui'; // Required for the Locale class

import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

class LocationService {
  Geocoding? _geocoding;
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

  /// Called internally only if Live GPS fetch fails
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

  /// Called only during GPS fetch.
  Future<Position?> getCurrentPosition() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      ).timeout(const Duration(seconds: 12));
    } catch (_) {
      // Indoors or backgrounded GPS timeout -> safe fallback to OS cached position
      return await getLastKnownPosition();
    }
  }

  /// Called after GPS fetch for geocoding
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

  Future<bool> openAppSettings() => Geolocator.openAppSettings();

  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}
