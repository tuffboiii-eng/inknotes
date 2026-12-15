import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inknotes/app.dart';
import 'package:inknotes/core/settings.dart';
import 'package:inknotes/data/database.dart';
import 'package:inknotes/data/library_repository.dart';
import 'package:inknotes/data/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Repository: Ordner, Notizbücher, Papierkorb', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = LibraryRepository(db);

    final folder = await repo.createFolder('Uni');
    final sub = await repo.createFolder('Mathe', parentId: folder);
    final book = await repo.createNotebook(title: 'Analysis', folderId: sub);

    var lib = await repo.watchLibrary().first;
    expect(lib.childFolders(null).map((f) => f.name), ['Uni']);
    expect(lib.notebooksIn(sub).single.title, 'Analysis');
    expect(lib.pathTo(sub).map((f) => f.name), ['Uni', 'Mathe']);
    expect(lib.isSelfOrDescendant(sub, folder), isTrue);

    // Ordner in den Papierkorb → Inhalt ist versteckt.
    await repo.trashFolder(folder);
    lib = await repo.watchLibrary().first;
    expect(lib.isNotebookLive(lib.notebooks.single), isFalse);
    expect(lib.trashedFolders.single.id, folder);

    await repo.restoreFolder(folder);
    lib = await repo.watchLibrary().first;
    expect(lib.isNotebookLive(lib.notebooks.single), isTrue);

    final copy = await repo.duplicateNotebook(book, titleSuffix: '(Kopie)');
    expect((await repo.watchPages(copy).first).length, 1);

    await repo.trashNotebook(book);
    await repo.emptyTrash();
    lib = await repo.watchLibrary().first;
    expect(lib.notebooks.map((n) => n.id), [copy]);

    await db.close();
  });

  testWidgets('App startet mit leerer Bibliothek', (tester) async {
    SharedPreferences.setMockInitialValues({'locale': 'de'});
    final prefs = await SharedPreferences.getInstance();
    final db = AppDatabase(NativeDatabase.memory());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          databaseProvider.overrideWithValue(db),
        ],
        child: const InkNotesApp(),
      ),
    );
    // Drift arbeitet mit echter Asynchronität – außerhalb der Fake-Zeit warten.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Dokumente'), findsWidgets);
    expect(find.text('Noch keine Dokumente'), findsOneWidget);
    // Baum abbauen, damit Drift seine Stream-Abos beendet.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
