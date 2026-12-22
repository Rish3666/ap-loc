import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import '../services/services.dart';
import '../services/supabase_config.dart';
import '../services/update_service.dart';
import '../theme/bw_theme.dart';

// -----------------------------------------------------------------------------
// Overridable dependency providers
// -----------------------------------------------------------------------------

final clockProvider = Provider<DateTime Function()>((Ref ref) {
  return DateTime.now;
});

final preferencesStoreProvider = Provider<PreferencesStore>((Ref ref) {
  return PreferencesStore.inMemory();
});

final professorRepositoryProvider = Provider<ProfessorRepository>((Ref ref) {
  return LocalProfessorRepository(
    store: ref.watch(preferencesStoreProvider),
    clock: ref.watch(clockProvider),
  );
});

final scanServiceProvider = Provider<ScanService>((Ref ref) {
  final service = EmptyScanService();
  ref.onDispose(() {
    service.dispose();
  });
  return service;
});

final permissionServiceProvider = Provider<PermissionService>((Ref ref) {
  return DefaultPermissionService();
});

final configServiceProvider = Provider<ConfigService>((Ref ref) {
  return DefaultConfigService();
});

final batteryServiceProvider = Provider<BatteryService>((Ref ref) {
  return PlatformBatteryService();
});

final supabaseClientProvider = Provider<SupabaseClient?>((Ref ref) => null);

final updateServiceProvider = Provider<KnockUpdateService>((Ref ref) {
  return KnockUpdateService();
});

// -----------------------------------------------------------------------------
// Local preferences state
// -----------------------------------------------------------------------------

@immutable
class AppPrefsState {
  const AppPrefsState({
    required this.consentAccepted,
    required this.onboardingDone,
    required this.sharingEnabled,
    required this.autoOffHour,
    required this.autoOffMinute,
    required this.profileTitle,
    required this.profileName,
    required this.profileDepartment,
    required this.profileEmail,
    required this.themeMode,
    required this.batteryBannerDismissed,
  });

  factory AppPrefsState.fromStore(PreferencesStore store) => AppPrefsState(
    consentAccepted: store.consentAccepted,
    onboardingDone: store.onboardingDone,
    sharingEnabled: store.sharingEnabled,
    autoOffHour: store.autoOffHour,
    autoOffMinute: store.autoOffMinute,
    profileTitle: store.profileTitle,
    profileName: store.profileName,
    profileDepartment: store.profileDepartment,
    profileEmail: store.profileEmail,
    themeMode: store.themeMode,
    batteryBannerDismissed: store.batteryBannerDismissed,
  );

  final bool consentAccepted;
  final bool onboardingDone;
  final bool sharingEnabled;
  final int autoOffHour;
  final int autoOffMinute;
  final String profileTitle;
  final String profileName;
  final String profileDepartment;
  final String profileEmail;
  final AppThemeMode themeMode;
  final bool batteryBannerDismissed;

  bool get hasProfile =>
      profileName.trim().isNotEmpty &&
      profileDepartment.trim().isNotEmpty &&
      isValidEmail(profileEmail);

  AppPrefsState copyWith({
    bool? consentAccepted,
    bool? onboardingDone,
    bool? sharingEnabled,
    int? autoOffHour,
    int? autoOffMinute,
    String? profileTitle,
    String? profileName,
    String? profileDepartment,
    String? profileEmail,
    AppThemeMode? themeMode,
    bool? batteryBannerDismissed,
  }) {
    return AppPrefsState(
      consentAccepted: consentAccepted ?? this.consentAccepted,
      onboardingDone: onboardingDone ?? this.onboardingDone,
      sharingEnabled: sharingEnabled ?? this.sharingEnabled,
      autoOffHour: autoOffHour ?? this.autoOffHour,
      autoOffMinute: autoOffMinute ?? this.autoOffMinute,
      profileTitle: profileTitle ?? this.profileTitle,
      profileName: profileName ?? this.profileName,
      profileDepartment: profileDepartment ?? this.profileDepartment,
      profileEmail: profileEmail ?? this.profileEmail,
      themeMode: themeMode ?? this.themeMode,
      batteryBannerDismissed:
          batteryBannerDismissed ?? this.batteryBannerDismissed,
    );
  }
}

class AppPrefsNotifier extends Notifier<AppPrefsState> {
  PreferencesStore get _store => ref.read(preferencesStoreProvider);

  @override
  AppPrefsState build() {
    return AppPrefsState.fromStore(ref.watch(preferencesStoreProvider));
  }

  Future<void> saveProfile({
    required String title,
    required String fullName,
    required String department,
    required String email,
  }) async {
    final cleanTitle = title.trim();
    final cleanName = fullName.trim();
    final cleanDept = department.trim();
    final cleanEmail = email.trim().toLowerCase();

    await _store.setProfile(
      title: cleanTitle,
      fullName: cleanName,
      department: cleanDept,
      email: cleanEmail,
    );
    state = state.copyWith(
      profileTitle: cleanTitle,
      profileName: cleanName,
      profileDepartment: cleanDept,
      profileEmail: cleanEmail,
    );
    ref.invalidate(professorProvider);

    // Mirror profile into Supabase Auth user_metadata so signing in on a
    // fresh install or after sign-out always restores it (even if no
    // faculty_locations row exists yet).
    final client = ref.read(supabaseClientProvider);
    if (client != null && client.auth.currentSession != null) {
      try {
        await client.auth.updateUser(
          UserAttributes(
            data: <String, dynamic>{
              'title': cleanTitle,
              'full_name': cleanName,
              'department': cleanDept,
            },
          ),
        );
      } catch (_) {}
    }
  }

  Future<void> setProfileEmail(String email) async {
    final normalized = email.trim().toLowerCase();
    await _store.setProfileEmail(normalized);
    state = state.copyWith(profileEmail: normalized);
  }

  /// Fetches the signed-in professor's existing profile from Supabase
  /// (`public.faculty_locations`, falling back to `user.userMetadata`) so
  /// returning accounts skip Profile Setup.
  /// Returns `true` if a complete real profile was restored from the server.
  Future<bool> restoreProfileFromSupabase(
    SupabaseClient client, {
    required String fallbackEmail,
  }) async {
    final user = client.auth.currentUser;
    if (user == null) return false;
    final resolvedEmail =
        (user.email?.trim().isNotEmpty == true ? user.email! : fallbackEmail)
            .trim()
            .toLowerCase();

    try {
      // 1) Try public.faculty_locations first.
      final row = await client
          .from(KnockSupabaseConfig.tableFacultyLocations)
          .select('faculty_name, department, availability, note')
          .eq('faculty_id', user.id)
          .maybeSingle()
          .timeout(const Duration(seconds: 6));

      if (row != null) {
        final rawName = (row['faculty_name'] as String? ?? '').trim();
        final dept = (row['department'] as String? ?? '').trim();
        if (rawName.isNotEmpty && dept.isNotEmpty) {
          final parsed = splitProfessorDisplayName(rawName);
          final availabilityRaw = (row['availability'] as String? ?? '').trim();
          if (availabilityRaw.isNotEmpty) {
            for (final value in Availability.values) {
              if (value.label.toLowerCase() == availabilityRaw.toLowerCase()) {
                await _store.setAvailability(value);
                break;
              }
            }
          }
          final note = (row['note'] as String? ?? '').trim();
          await _store.setNote(note);

          await _store.setProfile(
            title: parsed.title,
            fullName: parsed.fullName,
            department: dept,
            email: resolvedEmail,
          );
          state = state.copyWith(
            profileTitle: parsed.title,
            profileName: parsed.fullName,
            profileDepartment: dept,
            profileEmail: resolvedEmail,
          );
          ref.invalidate(professorProvider);
          await setConsentAccepted(true);
          await completeOnboarding();
          return true;
        }
      }
    } catch (_) {
      // Fall through to user_metadata check below.
    }

    // 2) Fall back to Supabase Auth user_metadata.
    final meta = user.userMetadata;
    if (meta != null) {
      final metaName = (meta['full_name'] as String? ?? '').trim();
      final metaDept = (meta['department'] as String? ?? '').trim();
      final metaTitle = (meta['title'] as String? ?? '').trim();
      if (metaName.isNotEmpty && metaDept.isNotEmpty) {
        await _store.setProfile(
          title: metaTitle,
          fullName: metaName,
          department: metaDept,
          email: resolvedEmail,
        );
        state = state.copyWith(
          profileTitle: metaTitle,
          profileName: metaName,
          profileDepartment: metaDept,
          profileEmail: resolvedEmail,
        );
        ref.invalidate(professorProvider);
        await setConsentAccepted(true);
        await completeOnboarding();
        return true;
      }
    }

    return false;
  }

  Future<void> setConsentAccepted(bool value) async {
    await _store.setConsentAccepted(value);
    state = state.copyWith(consentAccepted: value);
  }

  Future<void> completeOnboarding() async {
    await _store.setOnboardingDone(true);
    state = state.copyWith(onboardingDone: true);
  }

  Future<void> setSharingEnabled(bool value) async {
    await _store.setSharingEnabled(value);
    state = state.copyWith(sharingEnabled: value);
  }

  Future<void> setAutoOffTime(int hour, int minute) async {
    await _store.setAutoOffTime(hour, minute);
    state = state.copyWith(autoOffHour: hour, autoOffMinute: minute);
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    await _store.setThemeMode(mode);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> cycleThemeMode() => setThemeMode(state.themeMode.next);

  Future<void> dismissBatteryBanner() async {
    await _store.setBatteryBannerDismissed(true);
    state = state.copyWith(batteryBannerDismissed: true);
  }

  Future<void> resetAll() async {
    await _store.clearAll();
    state = AppPrefsState.fromStore(_store);
  }
}

final appPrefsProvider = NotifierProvider<AppPrefsNotifier, AppPrefsState>(
  AppPrefsNotifier.new,
);

// -----------------------------------------------------------------------------
// Battery optimization exemption provider
// -----------------------------------------------------------------------------

class BatteryExemptNotifier extends AsyncNotifier<bool> {
  BatteryService get _service => ref.read(batteryServiceProvider);

  @override
  Future<bool> build() => _service.isIgnoringBatteryOptimizations();

  Future<void> refresh() async {
    final allowed = await _service.isIgnoringBatteryOptimizations();
    if (ref.mounted) {
      state = AsyncData<bool>(allowed);
    }
  }

  Future<void> openSettings() => _service.openBatterySettings();
}

final batteryExemptProvider =
    AsyncNotifierProvider<BatteryExemptNotifier, bool>(
      BatteryExemptNotifier.new,
    );

// -----------------------------------------------------------------------------
// Professor profile & sharing controller
// -----------------------------------------------------------------------------

class ProfessorNotifier extends AsyncNotifier<Professor> {
  ProfessorRepository get _repo => ref.read(professorRepositoryProvider);
  int _mutationSeq = 0;

  @override
  Future<Professor> build() => _repo.getMe();

  Future<void> refresh() async {
    final seq = ++_mutationSeq;
    final updated = await _repo.getMe();
    if (ref.mounted && seq == _mutationSeq) {
      state = AsyncData<Professor>(updated);
    }
  }

  Future<void> setSharing(bool enabled) async {
    final seq = ++_mutationSeq;
    final current = state.value;
    if (current != null) {
      // Optimistic instant UI update (no wait for Supabase network round-trip).
      state = AsyncData<Professor>(
        current.copyWith(isSharing: enabled, clearPausedUntil: enabled),
      );
    }
    await ref.read(appPrefsProvider.notifier).setSharingEnabled(enabled);
    final updated = await _repo.setSharing(enabled);
    if (ref.mounted && seq == _mutationSeq) {
      state = AsyncData<Professor>(updated);
    }
  }

  Future<void> setAvailability(Availability availability) async {
    final seq = ++_mutationSeq;
    final current = state.value;
    if (current != null && current.availability != availability) {
      // Optimistic instant UI update so chip switching is buttery smooth.
      state = AsyncData<Professor>(
        current.copyWith(availability: availability),
      );
    }
    final updated = await _repo.setAvailability(availability);
    if (ref.mounted && seq == _mutationSeq) {
      state = AsyncData<Professor>(updated);
    }
  }

  Future<void> setNote(String note) async {
    final updated = await _repo.setNote(note);
    if (ref.mounted) {
      state = AsyncData<Professor>(updated);
    }
  }

  Future<void> pauseSharing(Duration duration) async {
    final updated = await _repo.pauseSharing(duration);
    if (ref.mounted) {
      state = AsyncData<Professor>(updated);
    }
  }

  Future<void> resumeSharing() async {
    final updated = await _repo.resumeSharing();
    await ref.read(appPrefsProvider.notifier).setSharingEnabled(true);
    if (ref.mounted) {
      state = AsyncData<Professor>(updated);
    }
  }

  Future<void> deleteMyData() async {
    await _repo.deleteMyData();
    await ref.read(appPrefsProvider.notifier).resetAll();
    final updated = await _repo.getMe();
    if (ref.mounted) {
      state = AsyncData<Professor>(updated);
    }
  }

  Future<void> signOut() async {
    await _repo.signOut();
    await ref.read(appPrefsProvider.notifier).resetAll();
    final updated = await _repo.getMe();
    if (ref.mounted) {
      state = AsyncData<Professor>(updated);
    }
  }
}

final professorProvider = AsyncNotifierProvider<ProfessorNotifier, Professor>(
  ProfessorNotifier.new,
);

// -----------------------------------------------------------------------------
// Permissions, config, and diagnostics providers
// -----------------------------------------------------------------------------

class PermissionNotifier extends AsyncNotifier<PermissionState> {
  PermissionService get _service => ref.read(permissionServiceProvider);

  @override
  Future<PermissionState> build() => _service.status();

  Future<PermissionState> requestPermissions() async {
    final result = await _service.request();
    if (ref.mounted) {
      state = AsyncData<PermissionState>(result);
    }
    return result;
  }

  Future<void> openSettings() => _service.openSettings();
}

final permissionStateProvider =
    AsyncNotifierProvider<PermissionNotifier, PermissionState>(
      PermissionNotifier.new,
    );

final appConfigProvider = FutureProvider<AppConfig>((Ref ref) {
  return ref.watch(configServiceProvider).loadConfig();
});

final recentScansProvider = FutureProvider<List<ScanResult>>((Ref ref) {
  return ref.watch(scanServiceProvider).getRecentScans();
});
