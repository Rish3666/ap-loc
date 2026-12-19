import 'package:shared_preferences/shared_preferences.dart';

/// Persists sticky mapper form context (`building`, `floor`, `burstCount`).
class PreferencesService {
  PreferencesService(this._prefs);

  static const String keyBuilding = 'mapper_building';
  static const String keyFloor = 'mapper_floor';
  static const String keyBurstCount = 'mapper_burst_count';
  static const String keyPendingSyncScanIds = 'pending_sync_scan_ids';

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

  List<String> get pendingSyncScanIds =>
      List<String>.unmodifiable(_prefs.getStringList(keyPendingSyncScanIds) ?? const <String>[]);

  Future<void> setBuilding(String value) =>
      _prefs.setString(keyBuilding, value.trim());

  Future<void> setFloor(String value) =>
      _prefs.setString(keyFloor, value.trim());

  Future<void> setBurstCount(int count) {
    final normalized = count == 3 ? 3 : 1;
    return _prefs.setInt(keyBurstCount, normalized);
  }

  Future<void> addPendingSyncScanIds(Iterable<String> scanIds) async {
    final current = List<String>.from(pendingSyncScanIds);
    var changed = false;
    for (final id in scanIds) {
      if (id.isNotEmpty && !current.contains(id)) {
        current.add(id);
        changed = true;
      }
    }
    if (changed) {
      await _prefs.setStringList(keyPendingSyncScanIds, current);
    }
  }

  Future<void> removePendingSyncScanId(String scanId) async {
    final current = List<String>.from(pendingSyncScanIds);
    if (current.remove(scanId)) {
      await _prefs.setStringList(keyPendingSyncScanIds, current);
    }
  }
}
