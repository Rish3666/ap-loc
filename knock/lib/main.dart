import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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

  runApp(
    ProviderScope(
      overrides: [
        preferencesStoreProvider.overrideWithValue(store),
      ],
      child: const ProfessorApp(),
    ),
  );
}
