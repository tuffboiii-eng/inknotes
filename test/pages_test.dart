import 'dart:typed_data';
import 'dart:ui';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inknotes/data/database.dart';
import 'package:inknotes/data/library_repository.dart';
import 'package:inknotes/models/enums.dart';

void main() {
  late AppDatabase db;
  late LibraryRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = LibraryRepository(db);
  });
  tearDown(() => db.close());

  Future<List<String>> ids(String book) async => [
    for (final p in await repo.getPages(book)) p.id,
  ];

  test('Seiten einfügen, duplizieren, sortieren, löschen', () async {
    final book = await repo.createNotebook(
      title: 'Test',
      template: PaperTemplate.grid,
    );
    final first = (await ids(book)).single;

    final before = await repo.insertPage(book, index: 0, likePageId: first);
    final after = await repo.insertPage(book, index: 2, likePageId: first);
    expect(await ids(book), [before, first, after]);
    expect((await repo.getPage(after)).template, PaperTemplate.grid.index);

    await repo.savePageStrokes(first, Uint8List.fromList([1, 2, 3]));
    final dup = await repo.duplicatePage(first);
    expect(await ids(book), [before, first, dup, after]);
    expect(await repo.loadPageStrokes(dup), [1, 2, 3]);

    await repo.reorderPages(book, [after, before, first, dup]);
    expect(await ids(book), [after, before, first, dup]);

    final deleted = await repo.getPage(before);
    expect(await repo.deletePage(before), isTrue);
    expect(await ids(book), [after, first, dup]);
    await repo.restorePage(deleted);
    expect(await ids(book), [after, before, first, dup]);

    await repo.setPageStyle(
      [first],
      template: PaperTemplate.dotted,
      paperColor: 0xFFFBF6EA,
    );
    expect((await repo.getPage(first)).template, PaperTemplate.dotted.index);

    final nb = await repo.watchNotebook(book).first;
    expect(nb!.pageCount, 4);
  });

  test('Letzte Seite bleibt erhalten', () async {
    final book = await repo.createNotebook(title: 'Eine Seite');
    expect(await repo.deletePage((await ids(book)).single), isFalse);
  });

  test('PDF-Notizbuch und Duplikat', () async {
    final pdf = Uint8List.fromList(List.generate(100, (i) => i));
    final book = await repo.createNotebookFromPdf(
      title: 'Skript',
      data: pdf,
      pageSizes: const [Size(595, 842), Size(842, 595)],
    );
    final pages = await repo.getPages(book);
    expect(pages.length, 2);
    expect(pages[1].width, 842);
    expect(pages.every((p) => p.pdfId != null), isTrue);
    expect([for (final p in pages) p.pdfPageIndex], [0, 1]);
    expect(await repo.loadPdf(pages.first.pdfId!), pdf);

    final copy = await repo.duplicateNotebook(book, titleSuffix: '(Kopie)');
    final copyPages = await repo.getPages(copy);
    expect(copyPages.first.pdfId, isNot(pages.first.pdfId));
    expect(await repo.loadPdf(copyPages.first.pdfId!), pdf);

    await repo.deleteNotebookPermanently(book);
    expect(await repo.loadPdf(pages.first.pdfId!), isNull);
    expect(await repo.loadPdf(copyPages.first.pdfId!), pdf);
  });
}
