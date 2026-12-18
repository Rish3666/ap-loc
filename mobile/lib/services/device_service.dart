import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';

/// Reads a non-PII hardware model string (e.g. `Google Pixel 8`) for CSV rows.
class DeviceService {
  DeviceService({DeviceInfoPlugin? plugin, String? overrideModel})
    // ignore: prefer_initializing_formals
    : _plugin = plugin,
      _cachedModel = overrideModel;

  final DeviceInfoPlugin? _plugin;
  String? _cachedModel;

  Future<String> getDeviceModel() async {
    if (_cachedModel != null && _cachedModel!.isNotEmpty) {
      return _cachedModel!;
    }
    try {
      if (!Platform.isAndroid) {
        _cachedModel = 'Android';
        return _cachedModel!;
      }
      final info = await (_plugin ?? DeviceInfoPlugin()).androidInfo;
      _cachedModel = formatAndroidModel(
        manufacturer: info.manufacturer,
        model: info.model,
      );
      return _cachedModel!;
    } catch (_) {
      return 'Android';
    }
  }

  /// Combines [manufacturer] and [model] cleanly without duplicating prefixes.
  static String formatAndroidModel({
    required String manufacturer,
    required String model,
  }) {
    final cleanManufacturer = manufacturer.trim();
    final cleanModel = model.trim();
    if (cleanModel.isEmpty && cleanManufacturer.isEmpty) {
      return 'Android';
    }
    if (cleanManufacturer.isEmpty) {
      return cleanModel;
    }
    if (cleanModel.isEmpty) {
      return cleanManufacturer;
    }
    if (cleanModel.toLowerCase().startsWith(cleanManufacturer.toLowerCase())) {
      return cleanModel;
    }
    return '$cleanManufacturer $cleanModel';
  }
}
