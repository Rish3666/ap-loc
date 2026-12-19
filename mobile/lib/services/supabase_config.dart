/// Public client-side Supabase configuration for Campus Mapper.
///
/// Uses ONLY the public publishable key (`sb_publishable_...`), which is safe
/// in client apps because Row Level Security restricts `anon` to:
/// - `INSERT`-only on `public.survey_scans` (raw logs stay unreadable)
/// - `SELECT`-only on `public.access_points` (aggregated AP lookup)
///
/// NEVER embed `sb_secret_...`, `service_role`, or database passwords here.
/// Override at build time with `--dart-define=SUPABASE_URL=...` and
/// `--dart-define=SUPABASE_PUBLISHABLE_KEY=...`.
class SupabaseConfig {
  const SupabaseConfig({
    required this.url,
    required this.publishableKey,
  });

  static const String _defaultUrl = 'https://mneisdmohpqxtxcajzgc.supabase.co';
  static const String _defaultPublishableKey =
      'sb_publishable_V0V79Wf7AgNPWc___7S-yQ_GClEfhQ2';

  static const SupabaseConfig fromEnvironment = SupabaseConfig(
    url: String.fromEnvironment('SUPABASE_URL', defaultValue: _defaultUrl),
    publishableKey: String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: _defaultPublishableKey,
    ),
  );

  final String url;
  final String publishableKey;

  String get normalizedBaseUrl => url.endsWith('/')
      ? url.substring(0, url.length - 1)
      : url;

  bool get isConfigured => url.trim().isNotEmpty && publishableKey.trim().isNotEmpty;
}
