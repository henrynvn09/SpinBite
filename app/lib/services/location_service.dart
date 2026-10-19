import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:app/config/app_config.dart';
import 'package:app/services/log_service.dart';

class UserLocation {
  final double latitude;
  final double longitude;

  const UserLocation({required this.latitude, required this.longitude});
}

enum LocationFailureReason {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  timeoutOrError,
}

class LocationResult {
  final UserLocation? location;
  final LocationFailureReason? failureReason;

  const LocationResult.success(UserLocation loc)
      : location = loc,
        failureReason = null;

  const LocationResult.failure(LocationFailureReason reason)
      : location = null,
        failureReason = reason;

  bool get isSuccess => location != null;
}

class LocationService {
  /// Test hook to inject custom location or mock failure in tests.
  static UserLocation? testLocationOverride =
      PlatformEnvironment.isTest ? const UserLocation(latitude: 32.7767, longitude: -96.7970) : null;
  static LocationFailureReason? testFailureOverride;

  /// Retrieves the device's real GPS position and status.
  static Future<LocationResult> requestPosition() async {
    if (PlatformEnvironment.isTest) {
      if (testFailureOverride != null) {
        return LocationResult.failure(testFailureOverride!);
      }
      if (testLocationOverride != null) {
        return LocationResult.success(testLocationOverride!);
      }
      return const LocationResult.failure(LocationFailureReason.permissionDenied);
    }

    try {
      if (!kIsWeb) {
        bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) {
          LogService.instance.warn('LOCATION', 'Location services are disabled on device.');
          return const LocationResult.failure(LocationFailureReason.serviceDisabled);
        }
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          LogService.instance.warn('LOCATION', 'Location permissions denied by user.');
          return const LocationResult.failure(LocationFailureReason.permissionDenied);
        }
      }

      if (permission == LocationPermission.deniedForever) {
        LogService.instance.warn('LOCATION', 'Location permissions are permanently denied.');
        return const LocationResult.failure(LocationFailureReason.permissionDeniedForever);
      }

      // Try last known position first on mobile for quick responsiveness
      Position? position;
      if (!kIsWeb) {
        try {
          position = await Geolocator.getLastKnownPosition();
          if (position != null) {
            LogService.instance.info('LOCATION', 'Acquired last known GPS position: ${position.latitude}, ${position.longitude}');
          }
        } catch (e) {
          LogService.instance.warn('LOCATION', 'getLastKnownPosition not available: $e');
        }
      }

      // Request fresh position with an 8-second timeout using LocationSettings
      try {
        final fresh = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 8),
          ),
        );
        position = fresh;
        LogService.instance.info('LOCATION', 'Acquired fresh GPS position: ${position.latitude}, ${position.longitude}');
      } catch (e) {
        LogService.instance.warn('LOCATION', 'Fresh GPS lookup timed out or failed: $e');
      }

      if (position != null) {
        return LocationResult.success(
          UserLocation(latitude: position.latitude, longitude: position.longitude),
        );
      }
      return const LocationResult.failure(LocationFailureReason.timeoutOrError);
    } catch (e) {
      LogService.instance.error('LOCATION', 'Failed to retrieve device location: $e');
      return const LocationResult.failure(LocationFailureReason.timeoutOrError);
    }
  }

  /// Convenience wrapper returning nullable UserLocation.
  static Future<UserLocation?> determinePosition() async {
    final result = await requestPosition();
    return result.location;
  }

  /// Opens the device app settings screen for location permission recovery.
  static Future<void> openAppSettings() async {
    try {
      await Geolocator.openAppSettings();
    } catch (_) {}
  }

  /// Opens the device location service settings (GPS toggle).
  static Future<void> openLocationSettings() async {
    try {
      await Geolocator.openLocationSettings();
    } catch (_) {}
  }
}
