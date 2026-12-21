import 'dart:async';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../theme/bw_theme.dart';

// -----------------------------------------------------------------------------
// Validation helpers
// -----------------------------------------------------------------------------

final RegExp _kStandardEmailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

bool isValidEmail(String email) {
  final normalized = email.trim().toLowerCase();
  if (normalized.isEmpty) return false;
  return _kStandardEmailRegex.hasMatch(normalized);
}

/// Kept as a thin alias so older callers/tests continue to compile.
bool isValidWoxsenEmail(String email) => isValidEmail(email);

String formatProfessorDisplayName(String title, String fullName) {
  final t = title.trim();
  final n = fullName.trim();
  if (n.isEmpty) return '';
  if (t.isEmpty) return n;
  return '$t $n';
}

/// Splits a saved display name like `"Dr. Farhan Ansari"` into `(title, name)`.
({String title, String fullName}) splitProfessorDisplayName(String rawName) {
  final trimmed = rawName.trim();
  for (final prefix in const <String>['Dr.', 'Prof.']) {
    if (trimmed.startsWith('$prefix ')) {
      final rest = trimmed.substring(prefix.length).trim();
      if (rest.isNotEmpty) {
        return (title: prefix, fullName: rest);
      }
    }
  }
  return (title: '', fullName: trimmed);
}

// -----------------------------------------------------------------------------
// Abstract interfaces
// -----------------------------------------------------------------------------

abstract class ProfessorRepository {
  Future<Professor> getMe();
  Future<Professor> setSharing(bool enabled);
  Future<Professor> setAvailability(Availability availability);
  Future<Professor> setNote(String note);
  Future<Professor> pauseSharing(Duration duration);
  Future<Professor> resumeSharing();
  Future<void> deleteMyData();
  Future<void> signOut();
}

/// Indoor Wi-Fi scan stream service (kept for future real scanner).
/// TODO: Implement using `wifi_scan` + `flutter_foreground_task` on Android.
abstract class ScanService {
  Stream<ScanResult> get results;
  Future<void> start();
  Future<void> stop();
  Future<List<ScanResult>> getRecentScans();
}

abstract class PermissionService {
  Future<PermissionState> status();
  Future<PermissionState> request();
  Future<void> openSettings();
}

/// Internal localization configuration (fixed default `3 min`; TODO: server config).
abstract class ConfigService {
  int get scanIntervalMinutes;
  int get marginDb;
  int get debounceCount;
  Future<AppConfig> loadConfig();
}

/// Direct Android battery-optimization exemption service via `MethodChannel`.
abstract class BatteryService {
  Future<bool> isIgnoringBatteryOptimizations();
  Future<bool> openBatterySettings();
}

// -----------------------------------------------------------------------------
// Concrete local implementations (zero fake data)
// -----------------------------------------------------------------------------

class LocalProfessorRepository implements ProfessorRepository {
  LocalProfessorRepository({
    required this._store,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final PreferencesStore _store;
  final DateTime Function() _clock;

  /// Clears expired pause automatically and returns the current state.
  Future<Professor> _currentAsync() async {
    final now = _clock();
    final storedPause = _store.pausedUntil;
    DateTime? activePause = storedPause;
    var sharing = _store.sharingEnabled;

    if (storedPause != null && !storedPause.isAfter(now)) {
      await _store.setPausedUntil(null);
      activePause = null;
      if (!sharing) {
        await _store.setSharingEnabled(true);
        sharing = true;
      }
    }

    return Professor(
      id: _store.profileEmail.isNotEmpty ? _store.profileEmail : 'local',
      name: formatProfessorDisplayName(_store.profileTitle, _store.profileName),
      department: _store.profileDepartment,
      email: _store.profileEmail,
      isSharing: sharing,
      availability: _store.availability,
      note: _store.note,
      pausedUntil: activePause,
    );
  }

  @override
  Future<Professor> getMe() => _currentAsync();

  @override
  Future<Professor> setSharing(bool enabled) async {
    await _store.setSharingEnabled(enabled);
    if (enabled) await _store.setPausedUntil(null);
    return _currentAsync();
  }

  @override
  Future<Professor> setAvailability(Availability availability) async {
    await _store.setAvailability(availability);
    return _currentAsync();
  }

  @override
  Future<Professor> setNote(String note) async {
    await _store.setNote(note.trim());
    return _currentAsync();
  }

  @override
  Future<Professor> pauseSharing(Duration duration) async {
    final end = _clock().add(duration);
    await _store.setPausedUntil(end);
    return _currentAsync();
  }

  @override
  Future<Professor> resumeSharing() async {
    await _store.setPausedUntil(null);
    await _store.setSharingEnabled(true);
    return _currentAsync();
  }

  @override
  Future<void> deleteMyData() => _store.clearAll();

  @override
  Future<void> signOut() => _store.clearAll();
}

class EmptyScanService implements ScanService {
  final StreamController<ScanResult> _controller =
      StreamController<ScanResult>.broadcast();

  @override
  Stream<ScanResult> get results => _controller.stream;

  @override
  Future<void> start() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<List<ScanResult>> getRecentScans() async => const <ScanResult>[];

  Future<void> dispose() => _controller.close();
}

class DefaultPermissionService implements PermissionService {
  PermissionState _state = PermissionState.unknown;

  @override
  Future<PermissionState> status() async => _state;

  @override
  Future<PermissionState> request() async {
    _state = PermissionState.granted;
    return _state;
  }

  @override
  Future<void> openSettings() async {}
}

class DefaultConfigService implements ConfigService {
  DefaultConfigService({
    this.scanIntervalMinutes = 3,
    this.marginDb = 10,
    this.debounceCount = 2,
  });

  @override
  final int scanIntervalMinutes;
  @override
  final int marginDb;
  @override
  final int debounceCount;

  @override
  Future<AppConfig> loadConfig() async => AppConfig(
    scanIntervalMinutes: scanIntervalMinutes,
    marginDb: marginDb,
    debounceCount: debounceCount,
  );
}

/// Calls Kotlin `MainActivity` via `MethodChannel("edu.woxsen.knock/battery")`.
class PlatformBatteryService implements BatteryService {
  static const MethodChannel _channel = MethodChannel('edu.woxsen.knock/battery');

  @override
  Future<bool> isIgnoringBatteryOptimizations() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'isIgnoringBatteryOptimizations',
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> openBatterySettings() async {
    try {
      final result = await _channel.invokeMethod<dynamic>('openBatterySettings');
      if (result is String) return result.isNotEmpty;
      if (result is bool) return result;
      return false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

// -----------------------------------------------------------------------------
// Local persistence via SharedPreferences (with in-memory test mode)
// -----------------------------------------------------------------------------

class PreferencesStore {
  PreferencesStore(this._prefs) : _memory = null;
  PreferencesStore.inMemory() : _prefs = null, _memory = <String, Object>{};

  static const String keyConsent = 'prof_consent_accepted';
  static const String keyOnboardingDone = 'prof_onboarding_done';
  static const String keySharing = 'prof_sharing_enabled';
  static const String keyAutoOffHour = 'prof_auto_off_hour';
  static const String keyAutoOffMinute = 'prof_auto_off_minute';
  static const String keyProfileTitle = 'knock_profile_title';
  static const String keyProfileName = 'knock_profile_name';
  static const String keyProfileDepartment = 'knock_profile_department';
  static const String keyProfileEmail = 'knock_profile_email';
  static const String keyAvailability = 'knock_availability';
  static const String keyNote = 'knock_note';
  static const String keyPausedUntilMs = 'knock_paused_until_ms';
  static const String keyThemeMode = 'knock_theme_mode';
  static const String keyBatteryBannerDismissed = 'knock_battery_banner_dismissed';
  static const String keyUpdateEtag = 'knock_update_etag';
  static const String keyUpdateLastCheckMs = 'knock_update_last_check_ms';
  static const String keyUpdateSnoozedVersion = 'knock_update_snoozed_version';
  static const String keyUpdateSnoozedUntilMs = 'knock_update_snoozed_until_ms';
  static const String keyDemoSignedIn = 'knock_demo_signed_in';

  final SharedPreferences? _prefs;
  final Map<String, Object>? _memory;

  static Future<PreferencesStore> open() async {
    final prefs = await SharedPreferences.getInstance();
    return PreferencesStore(prefs);
  }

  bool _getBool(String key, {bool fallback = false}) {
    final p = _prefs;
    if (p != null) return p.getBool(key) ?? fallback;
    return (_memory![key] as bool?) ?? fallback;
  }

  int _getInt(String key, {required int fallback}) {
    final p = _prefs;
    if (p != null) return p.getInt(key) ?? fallback;
    return (_memory![key] as int?) ?? fallback;
  }

  String _getString(String key, {String fallback = ''}) {
    final p = _prefs;
    if (p != null) return p.getString(key) ?? fallback;
    return (_memory![key] as String?) ?? fallback;
  }

  Future<void> _setBool(String key, bool value) async {
    final p = _prefs;
    if (p != null) {
      await p.setBool(key, value);
    } else {
      _memory![key] = value;
    }
  }

  Future<void> _setInt(String key, int value) async {
    final p = _prefs;
    if (p != null) {
      await p.setInt(key, value);
    } else {
      _memory![key] = value;
    }
  }

  Future<void> _setString(String key, String value) async {
    final p = _prefs;
    if (p != null) {
      await p.setString(key, value);
    } else {
      _memory![key] = value;
    }
  }

  Future<void> _remove(String key) async {
    final p = _prefs;
    if (p != null) {
      await p.remove(key);
    } else {
      _memory!.remove(key);
    }
  }

  bool get consentAccepted => _getBool(keyConsent);
  bool get onboardingDone => _getBool(keyOnboardingDone);
  bool get sharingEnabled => _getBool(keySharing);
  int get autoOffHour => _getInt(keyAutoOffHour, fallback: 18);
  int get autoOffMinute => _getInt(keyAutoOffMinute, fallback: 0);

  String get profileTitle => _getString(keyProfileTitle);
  String get profileName => _getString(keyProfileName);
  String get profileDepartment => _getString(keyProfileDepartment);
  String get profileEmail => _getString(keyProfileEmail);
  bool get hasProfile =>
      profileName.trim().isNotEmpty &&
      profileDepartment.trim().isNotEmpty &&
      isValidEmail(profileEmail);

  Availability get availability {
    final raw = _getInt(keyAvailability, fallback: Availability.free.index);
    if (raw < 0 || raw >= Availability.values.length) {
      return Availability.free;
    }
    return Availability.values[raw];
  }

  String get note => _getString(keyNote);

  DateTime? get pausedUntil {
    final ms = _getInt(keyPausedUntilMs, fallback: 0);
    if (ms <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  AppThemeMode get themeMode {
    final raw = _getInt(keyThemeMode, fallback: AppThemeMode.oledDark.index);
    if (raw < 0 || raw >= AppThemeMode.values.length) {
      return AppThemeMode.oledDark;
    }
    return AppThemeMode.values[raw];
  }

  bool get batteryBannerDismissed => _getBool(keyBatteryBannerDismissed);

  bool get demoSignedIn => _getBool(keyDemoSignedIn);

  String? get updateEtag {
    final val = _getString(keyUpdateEtag);
    return val.isEmpty ? null : val;
  }

  DateTime? get updateLastCheck {
    final ms = _getInt(keyUpdateLastCheckMs, fallback: 0);
    return ms <= 0 ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  String? get updateSnoozedVersion {
    final val = _getString(keyUpdateSnoozedVersion);
    return val.isEmpty ? null : val;
  }

  DateTime? get updateSnoozedUntil {
    final ms = _getInt(keyUpdateSnoozedUntilMs, fallback: 0);
    return ms <= 0 ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> setConsentAccepted(bool value) => _setBool(keyConsent, value);
  Future<void> setOnboardingDone(bool value) => _setBool(keyOnboardingDone, value);
  Future<void> setSharingEnabled(bool value) => _setBool(keySharing, value);

  Future<void> setAutoOffTime(int hour, int minute) async {
    await _setInt(keyAutoOffHour, hour.clamp(0, 23));
    await _setInt(keyAutoOffMinute, minute.clamp(0, 59));
  }

  Future<void> setProfile({
    required String title,
    required String fullName,
    required String department,
    required String email,
  }) async {
    await _setString(keyProfileTitle, title.trim());
    await _setString(keyProfileName, fullName.trim());
    await _setString(keyProfileDepartment, department.trim());
    await _setString(keyProfileEmail, email.trim().toLowerCase());
  }

  Future<void> setAvailability(Availability value) =>
      _setInt(keyAvailability, value.index);

  Future<void> setNote(String value) => _setString(keyNote, value.trim());

  Future<void> setPausedUntil(DateTime? value) {
    if (value == null) return _remove(keyPausedUntilMs);
    return _setInt(keyPausedUntilMs, value.millisecondsSinceEpoch);
  }

  Future<void> setThemeMode(AppThemeMode mode) =>
      _setInt(keyThemeMode, mode.index);

  Future<void> setBatteryBannerDismissed(bool value) =>
      _setBool(keyBatteryBannerDismissed, value);

  Future<void> setDemoSignedIn(bool value) =>
      _setBool(keyDemoSignedIn, value);

  Future<void> setProfileEmail(String email) =>
      _setString(keyProfileEmail, email.trim().toLowerCase());

  Future<void> setUpdateEtag(String? etag) =>
      etag == null ? _remove(keyUpdateEtag) : _setString(keyUpdateEtag, etag);

  Future<void> setUpdateLastCheck(DateTime time) =>
      _setInt(keyUpdateLastCheckMs, time.millisecondsSinceEpoch);

  Future<void> setUpdateSnooze(String version, DateTime until) async {
    await _setString(keyUpdateSnoozedVersion, version);
    await _setInt(keyUpdateSnoozedUntilMs, until.millisecondsSinceEpoch);
  }

  Future<void> clearUpdateSnooze() async {
    await _remove(keyUpdateSnoozedVersion);
    await _remove(keyUpdateSnoozedUntilMs);
  }

  Future<void> clearAll() async {
    for (final key in <String>[
      keyConsent,
      keyOnboardingDone,
      keySharing,
      keyAutoOffHour,
      keyAutoOffMinute,
      keyProfileTitle,
      keyProfileName,
      keyProfileDepartment,
      keyProfileEmail,
      keyAvailability,
      keyNote,
      keyPausedUntilMs,
      keyBatteryBannerDismissed,
      keyDemoSignedIn,
    ]) {
      await _remove(key);
    }
  }
}
