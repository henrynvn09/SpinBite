import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:app/config/app_config.dart';
import 'package:app/services/log_service.dart';

class UserLocation {
  final double latitude;
  final double longitude;

  const UserLocation({required this.latitude, required this.longitude});
}

class LocationService {
  static const double defaultLatitude = 32.7767;
  static const double defaultLongitude = -96.7970;

  /// Retrieves the device's real GPS position.
  /// Skips during automated tests and returns null on failure or denied permissions.
  static Future<UserLocation?> determinePosition() async {
    if (kIsWeb || PlatformEnvironment.isTest) {
      return null;
    }

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        LogService.instance.warn('LOCATION', 'Location services are disabled on device.');
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          LogService.instance.warn('LOCATION', 'Location permissions denied by user.');
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        LogService.instance.warn('LOCATION', 'Location permissions are permanently denied.');
        return null;
      }

      // Try last known position first for quick responsiveness
      Position? position = await Geolocator.getLastKnownPosition();
      if (position != null) {
        LogService.instance.info('LOCATION', 'Acquired last known GPS position: ${position.latitude}, ${position.longitude}');
      }

      // Request fresh position with a 4-second timeout using LocationSettings
      try {
        final fresh = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 4),
          ),
        );
        position = fresh;
        LogService.instance.info('LOCATION', 'Acquired fresh GPS position: ${position.latitude}, ${position.longitude}');
      } catch (e) {
        LogService.instance.warn('LOCATION', 'Fresh GPS lookup timed out or failed: $e');
      }

      if (position != null) {
        return UserLocation(latitude: position.latitude, longitude: position.longitude);
      }
    } catch (e) {
      LogService.instance.error('LOCATION', 'Failed to retrieve device location: $e');
    }
    return null;
  }
}

