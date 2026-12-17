import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/appearance.dart';
import 'core/settings.dart';
import 'core/theme.dart';
import 'features/editor/toolbar/editor_theme.dart';
import 'features/library/library_shell.dart';
import 'features/search/text_indexer.dart';
import 'l10n/gen/app_localizations.dart';

class InkNotesApp extends ConsumerWidget {
  const InkNotesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    EditorColors.apply(ref.watch(appearanceProvider));
    // Farbwechsel: alles neu zeichnen, auch geöffnete Editoren in Tabs
    // und konstante Widgets, die sonst ihre alten Farben behielten.
    ref.listen(appearanceProvider, (prev, next) {
      if (prev == next) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        void rebuild(Element el) {
          el.markNeedsBuild();
          el.visitChildren(rebuild);
        }

        WidgetsBinding.instance.rootElement?.visitChildren(rebuild);
      });
    });
    // Texterkennung für die Suche im Hintergrund (nur iPad-App).
    final lang =
        settings.locale?.languageCode ??
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    ref.read(textIndexerProvider)
      ..languages = lang == 'en'
          ? const ['en-US', 'de-DE']
          : const ['de-DE', 'en-US']
      ..start();
    return MaterialApp(
      title: 'InkNotes',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: settings.themeMode,
      locale: settings.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      home: const LibraryShell(),
    );
  }
}
