import 'dart:ui';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inknotes/data/database.dart';
import 'package:inknotes/data/library_repository.dart';
import 'package:inknotes/features/backup/backup_service.dart';
import 'package:inknotes/features/editor/elements/page_element.dart';
import 'package:inknotes/features/editor/ink/stroke.dart';
import 'package:inknotes/features/search/note_search.dart';
import 'package:inknotes/features/search/page_text.dart';

Stroke _stroke() => Stroke(
  points: const [
    InkPoint(10, 10, 0.5),
    InkPoint(60, 20, 0.5),
    InkPoint(120, 15, 0.5),
  ],
  color: 0xFF000000,
  width: 2,
  tool: InkTool.pen,
  penType: PenType.ballpoint,
  hasPressure: false,
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('Seitentext', () {
    test('Erkannter Text: Kodieren und Lesen', () {
      final lines = [
        const TextLine('Hallo Welt', Rect.fromLTWH(10, 20, 100, 18)),
        const TextLine('Einkaufsliste', Rect.fromLTWH(10, 50, 120, 18)),
      ];
      final back = decodeRecognized(encodeRecognized(lines));
      expect(back.map((l) => l.text), ['Hallo Welt', 'Einkaufsliste']);
      expect(back[1].rect, const Rect.fromLTWH(10, 50, 120, 18));
      expect(decodeRecognized('kaputt'), isEmpty);
      expect(decodeRecognized(null), isEmpty);
    });

    test('Treffer ohne Groß-/Kleinschreibung, mit Ausschnitt und Lage', () {
      final lines = [
        const TextLine(
          'Mathe Hausaufgaben bis Freitag',
          Rect.fromLTWH(0, 100, 300, 20),
        ),
        const TextLine(
          'Notiz',
          Rect.fromLTWH(0, 0, 50, 20),
          handwriting: false,
        ),
      ];
      final m = findMatches('hausaufgaben', lines);
      expect(m, hasLength(1));
      expect(m.first.handwriting, isTrue);
      expect(m.first.snippet, contains('Hausaufgaben'));
      // anteilig eingegrenzt: nicht die ganze Zeile
      expect(m.first.rect.width, lessThan(200));
      expect(m.first.rect.left, greaterThan(40));
      expect(findMatches('NOTIZ', lines).single.handwriting, isFalse);
      expect(findMatches('', lines), isEmpty);
      expect(findMatches('xyz', lines), isEmpty);
    });
  });

  group('Datenbank', () {
    late AppDatabase db;
    late LibraryRepository repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = LibraryRepository(db);
    });
    tearDown(() => db.close());

    Future<String> firstPage(String nb) async =>
        (await repo.getPages(nb)).first.id;

    test('Speichern macht die Texterkennung ungültig', () async {
      final nb = await repo.createNotebook(title: 'A');
      final page = await firstPage(nb);
      await repo.savePageContent(page, encodeStrokes([_stroke()]), null);

      // Gerade bearbeitet → noch nicht dran
      expect(await repo.nextPageToRecognize(), isNull);
      final next = await repo.nextPageToRecognize(quietFor: Duration.zero);
      expect(next?.id, page);

      final ok = await repo.saveRecognizedText(
        page,
        encodeRecognized([const TextLine('Hallo', Rect.fromLTWH(0, 0, 9, 9))]),
        seenUpdatedAt: next!.updatedAt,
      );
      expect(ok, isTrue);
      expect(await repo.nextPageToRecognize(quietFor: Duration.zero), isNull);
      expect(await repo.recognitionProgress(), (1, 1));

      // erneut bearbeitet → wieder offen, veraltetes Ergebnis wird verworfen
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await repo.savePageContent(page, encodeStrokes([_stroke()]), null);
      expect(
        await repo.saveRecognizedText(
          page,
          '{"v":1,"l":[]}',
          seenUpdatedAt: next.updatedAt,
        ),
        isFalse,
      );
      expect(await repo.recognitionProgress(), (0, 1));
    });

    test('Suche findet getippten Text und Handschrift', () async {
      final a = await repo.createNotebook(title: 'Schule');
      final b = await repo.createNotebook(title: 'Privat');
      final pa = await firstPage(a);
      final pb = await firstPage(b);
      await repo.savePageContent(
        pa,
        Uint8List(0),
        encodeElements([
          TextElement(
            id: 't1',
            rect: const Rect.fromLTWH(40, 40, 200, 30),
            text: 'Vokabeln lernen',
          ),
        ]),
      );
      final page = await repo.getPage(pb);
      await repo.saveRecognizedText(
        pb,
        encodeRecognized([
          const TextLine('Vokabeltest am Montag', Rect.fromLTWH(0, 0, 200, 20)),
        ]),
        seenUpdatedAt: page.updatedAt,
      );

      final all = await searchNotes(repo, 'vokabel');
      expect(all.map((h) => h.notebookId).toSet(), {a, b});
      final typed = all.firstWhere((h) => h.notebookId == a);
      expect(typed.matches.single.handwriting, isFalse);
      expect(typed.matches.single.rect, const Rect.fromLTWH(40, 40, 200, 30));

      final onlyB = await searchNotes(repo, 'montag', notebookId: b);
      expect(onlyB.single.pageId, pb);
      expect(await searchNotes(repo, 'montag', notebookId: a), isEmpty);
      expect(await searchNotes(repo, 'v'), isEmpty); // zu kurz
    });

    test('Sicherung und Wiederherstellung', () async {
      final folder = await repo.createFolder('Uni');
      final nb = await repo.createNotebook(title: 'Physik', folderId: folder);
      final page = await firstPage(nb);
      final asset = await repo.addAsset(
        nb,
        Uint8List.fromList([1, 2, 3, 4]),
      );
      await repo.savePageContent(
        page,
        encodeStrokes([_stroke()]),
        encodeElements([
          ImageElement(
            id: 'i1',
            rect: const Rect.fromLTWH(0, 0, 50, 50),
            assetId: asset,
          ),
        ]),
      );
      await repo.addPdfPages(
        nb,
        name: 'Skript',
        data: Uint8List.fromList(List.generate(100, (i) => i)),
        pageSizes: const [Size(595, 842)],
      );
      await repo.addPage(nb);

      final zip = await createBackup(db);
      expect(zip.length, greaterThan(100));

      // In eine leere Datenbank einspielen
      final db2 = AppDatabase(NativeDatabase.memory());
      addTearDown(db2.close);
      final repo2 = LibraryRepository(db2);
      final r = await restoreBackup(db2, zip);
      expect(r.notebooks, 1);
      expect(r.folders, 1);

      final nb2 = await (db2.select(db2.notebooks)).getSingle();
      expect(nb2.title, 'Physik');
      expect(nb2.folderId, folder);
      final pages = await repo2.getPages(nb);
      expect(pages, hasLength(3));
      final (strokes, elements) = await repo2.loadPageContent(page);
      expect(decodeStrokes(strokes), hasLength(1));
      expect(decodeElements(elements).single, isA<ImageElement>());
      expect(await repo2.loadAsset(nb, asset), [1, 2, 3, 4]);
      final pdfPage = pages.firstWhere((p) => p.pdfId != null);
      expect((await repo2.loadPdf(pdfPage.pdfId!))?.length, 100);

      // Ein zweites Mal: nichts doppelt
      final again = await restoreBackup(db2, zip);
      expect(again.notebooks, 0);
      expect(again.skipped, 1);
      expect(await db2.select(db2.notebooks).get(), hasLength(1));
    });

    test('Fremde Dateien werden abgelehnt', () async {
      expect(
        () => restoreBackup(db, Uint8List.fromList([1, 2, 3])),
        throwsA(isA<BackupFormatException>()),
      );
    });
  });
}
