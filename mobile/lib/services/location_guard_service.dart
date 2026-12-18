import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

/// Readiness states for Precise Location + system Location toggle.
enum LocationGuardStatus {
  ready,
  permissionDenied,
  permissionPermanentlyDenied,
  approximateOnly,
  locationServiceOff,
}

extension LocationGuardStatusX on LocationGuardStatus {
  bool get isReady => this == LocationGuardStatus.ready;

  /// Short zero-jargon banner message matching `.planning/UI-SPEC.md`.
  String get message {
    switch (this) {
      case LocationGuardStatus.ready:
        return '';
      case LocationGuardStatus.permissionDenied:
        return 'Location access needed';
      case LocationGuardStatus.permissionPermanentlyDenied:
        return 'Location access blocked';
      case LocationGuardStatus.approximateOnly:
        return 'Location access needed';
      case LocationGuardStatus.locationServiceOff:
        return 'Location is off';
    }
  }

  /// Short banner action label matching `.planning/UI-SPEC.md`.
  String get actionLabel {
    switch (this) {
      case LocationGuardStatus.ready:
        return '';
      case LocationGuardStatus.permissionDenied:
        return 'Allow';
      case LocationGuardStatus.permissionPermanentlyDenied:
      case LocationGuardStatus.approximateOnly:
        return 'Settings';
      case LocationGuardStatus.locationServiceOff:
        return 'Turn on';
    }
  }
}

/// Injectable platform abstraction for unit-testing [LocationGuardService].
abstract class LocationGuardBackend {
  Future<ph.PermissionStatus> locationPermissionStatus();
  Future<ph.PermissionStatus> requestLocationPermission();
  Future<bool> requiresNearbyWifiPermission();
  Future<ph.PermissionStatus> nearbyWifiPermissionStatus();
  Future<ph.PermissionStatus> requestNearbyWifiPermission();
  Future<LocationAccuracyStatus> locationAccuracy();
  Future<bool> isLocationServiceEnabled();
  Future<bool> openLocationSettings();
  Future<bool> openAppSettings();
}

class _PlatformLocationGuardBackend implements LocationGuardBackend {
  int? _cachedAndroidSdkInt;

  @override
  Future<ph.PermissionStatus> locationPermissionStatus() =>
      ph.Permission.locationWhenInUse.status;

  @override
  Future<ph.PermissionStatus> requestLocationPermission() =>
      ph.Permission.locationWhenInUse.request();

  @override
  Future<bool> requiresNearbyWifiPermission() async {
    if (!Platform.isAndroid) return false;
    try {
      _cachedAndroidSdkInt ??=
          (await DeviceInfoPlugin().androidInfo).version.sdkInt;
      return _cachedAndroidSdkInt! >= 33;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<ph.PermissionStatus> nearbyWifiPermissionStatus() =>
      ph.Permission.nearbyWifiDevices.status;

  @override
  Future<ph.PermissionStatus> requestNearbyWifiPermission() =>
      ph.Permission.nearbyWifiDevices.request();

  @override
  Future<LocationAccuracyStatus> locationAccuracy() async {
    try {
      return await Geolocator.getLocationAccuracy();
    } catch (_) {
      return LocationAccuracyStatus.unknown;
    }
  }

  @override
  Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  @override
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<bool> openAppSettings() => ph.openAppSettings();
}

/// Checks Precise Location permission (+ Android 13+ Nearby Wi-Fi Devices)
/// and system Location toggle before allowing scans.
class LocationGuardService {
  LocationGuardService({LocationGuardBackend? backend})
    : _backend = backend ?? _PlatformLocationGuardBackend();

  final LocationGuardBackend _backend;

  Future<LocationGuardStatus> checkStatus() async {
    final locationStatus = await _backend.locationPermissionStatus();
    if (locationStatus.isPermanentlyDenied || locationStatus.isRestricted) {
      return LocationGuardStatus.permissionPermanentlyDenied;
    }
    if (!locationStatus.isGranted) {
      return LocationGuardStatus.permissionDenied;
    }

    if (await _backend.requiresNearbyWifiPermission()) {
      final nearbyStatus = await _backend.nearbyWifiPermissionStatus();
      if (nearbyStatus.isPermanentlyDenied || nearbyStatus.isRestricted) {
        return LocationGuardStatus.permissionPermanentlyDenied;
      }
      if (!nearbyStatus.isGranted) {
        return LocationGuardStatus.permissionDenied;
      }
    }

    final accuracy = await _backend.locationAccuracy();
    if (accuracy == LocationAccuracyStatus.reduced) {
      return LocationGuardStatus.approximateOnly;
    }

    final serviceEnabled = await _backend.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationGuardStatus.locationServiceOff;
    }

    return LocationGuardStatus.ready;
  }

  Future<LocationGuardStatus> requestPermission() async {
    final locationStatus = await _backend.requestLocationPermission();
    if (locationStatus.isPermanentlyDenied || locationStatus.isRestricted) {
      return LocationGuardStatus.permissionPermanentlyDenied;
    }
    if (!locationStatus.isGranted) {
      return LocationGuardStatus.permissionDenied;
    }

    if (await _backend.requiresNearbyWifiPermission()) {
      final nearbyStatus = await _backend.requestNearbyWifiPermission();
      if (nearbyStatus.isPermanentlyDenied || nearbyStatus.isRestricted) {
        return LocationGuardStatus.permissionPermanentlyDenied;
      }
      if (!nearbyStatus.isGranted) {
        return LocationGuardStatus.permissionDenied;
      }
    }

    return checkStatus();
  }

  Future<bool> openLocationSettings() => _backend.openLocationSettings();

  Future<bool> openAppSettings() => _backend.openAppSettings();
}
