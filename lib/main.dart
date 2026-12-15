import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/settings.dart';
import 'data/database.dart';
import 'data/library_repository.dart';
import 'data/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  // Im Browser kein Kontextmenü bei langem Drücken / Rechtsklick.
  if (kIsWeb) await BrowserContextMenu.disableContextMenu();

  final prefs = await SharedPreferences.getInstance();
  final db = AppDatabase.defaults();

  // Alte Papierkorb-Einträge (> 30 Tage) im Hintergrund aufräumen.
  LibraryRepository(db).purgeTrash().ignore();

  runApp(
    ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        databaseProvider.overrideWithValue(db),
      ],
      child: const InkNotesApp(),
    ),
  );
}
