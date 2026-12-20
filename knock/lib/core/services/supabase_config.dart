/// Public client-side Supabase configuration for **KNOCK**.
///
/// Mirrors `mobile/lib/services/supabase_config.dart`: reads `--dart-define`
/// values first, falling back to the public project URL and publishable key
/// (`sb_publishable_...`) so CI builds work cleanly without secret injection.
///
/// NEVER embed `service_role`, `sb_secret_...`, or database passwords here.
abstract final class KnockSupabaseConfig {
  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://mneisdmohpqxtxcajzgc.supabase.co',
  );

  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_V0V79Wf7AgNPWc___7S-yQ_GClEfhQ2',
  );

  static const String tableFacultyLocations = 'faculty_locations';
  static const String rpcLocateRoom = 'locate_room';
}
