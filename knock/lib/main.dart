import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/core.dart';
import 'professor_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  PreferencesStore store;
  try {
    store = await PreferencesStore.open();
  } catch (_) {
    store = PreferencesStore.inMemory();
  }

  // Delete any leftover downloaded update APK from a previous session.
  await KnockUpdateService().cleanupCachedApk();

  SupabaseClient? supabaseClient;
  try {
    await Supabase.initialize(
      url: KnockSupabaseConfig.url,
      publishableKey: KnockSupabaseConfig.publishableKey,
    );
    supabaseClient = Supabase.instance.client;
  } catch (_) {
    // Allow app to launch cleanly even if offline during cold start.
  }

  final repo = supabaseClient != null
      ? SupabaseProfessorRepository(client: supabaseClient, store: store)
      : LocalProfessorRepository(store: store);

  runApp(
    ProviderScope(
      overrides: [
        preferencesStoreProvider.overrideWithValue(store),
        supabaseClientProvider.overrideWithValue(supabaseClient),
        professorRepositoryProvider.overrideWithValue(repo),
      ],
      child: const ProfessorApp(),
    ),
  );
}
