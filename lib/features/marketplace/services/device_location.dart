import 'dart:async';
import 'package:geolocator/geolocator.dart';

class DeviceLocation {
  const DeviceLocation({required this.latitude, required this.longitude,
    required this.accuracyMeters, required this.precise});
  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final bool precise;
}

class DeviceLocationException implements Exception {
  const DeviceLocationException(this.message);
  final String message;
}

class DeviceLocationService {
  const DeviceLocationService();

  Future<DeviceLocation> getCurrent() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const DeviceLocationException(
          'Location services are off. Turn them on or choose a point on the map.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw const DeviceLocationException(
          'Location permission was denied. Choose a point on the map instead.');
      }
      if (permission == LocationPermission.deniedForever) {
        throw const DeviceLocationException(
          'Location permission is blocked. Enable it in device or browser settings, or choose a point manually.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 15)));
      var precise = false;
      try {
        precise = await Geolocator.getLocationAccuracy() == LocationAccuracyStatus.precise;
      } on UnsupportedError {
        // Some browsers do not expose precise/approximate permission status.
      }
      return DeviceLocation(latitude: position.latitude, longitude: position.longitude,
        accuracyMeters: position.accuracy, precise: precise);
    } on DeviceLocationException {
      rethrow;
    } on TimeoutException {
      throw const DeviceLocationException(
        'Location timed out. Move to an open area or choose a point on the map.');
    } on LocationServiceDisabledException {
      throw const DeviceLocationException(
        'Location services are off. Turn them on or choose a point manually.');
    } on PermissionDeniedException {
      throw const DeviceLocationException(
        'Location permission was denied. Choose a point on the map instead.');
    } catch (_) {
      throw const DeviceLocationException(
        'Could not get this device’s location. Choose a point on the map instead.');
    }
  }
}
