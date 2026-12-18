import 'package:shared_preferences/shared_preferences.dart';

/// Persists sticky mapper form context (`building`, `floor`, `burstCount`).
class PreferencesService {
  PreferencesService(this._prefs);

  static const String keyBuilding = 'mapper_building';
  static const String keyFloor = 'mapper_floor';
  static const String keyBurstCount = 'mapper_burst_count';

  final SharedPreferences _prefs;

  static Future<PreferencesService> open() async {
    final prefs = await SharedPreferences.getInstance();
    return PreferencesService(prefs);
  }

  String get building => _prefs.getString(keyBuilding) ?? '';

  String get floor => _prefs.getString(keyFloor) ?? '';

  /// Normalized to `1` or `3` (defaults to `1`).
  int get burstCount {
    final raw = _prefs.getInt(keyBurstCount);
    return raw == 3 ? 3 : 1;
  }

  Future<void> setBuilding(String value) =>
      _prefs.setString(keyBuilding, value.trim());

  Future<void> setFloor(String value) =>
      _prefs.setString(keyFloor, value.trim());

  Future<void> setBurstCount(int count) {
    final normalized = count == 3 ? 3 : 1;
    return _prefs.setInt(keyBurstCount, normalized);
  }
}
