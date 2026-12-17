import 'dart:async';

import 'package:drift/drift.dart';
import 'package:flutter/painting.dart' show Size;
import 'package:uuid/uuid.dart';

import '../models/enums.dart';
import 'database.dart';

const _uuid = Uuid();

/// Momentaufnahme der gesamten Bibliothek (nur Metadaten, ohne Seiteninhalte).
///
/// Bibliotheken sind klein (hunderte Einträge), daher wird gefiltert und
/// sortiert in Dart – das hält die Abfragen einfach und die UI reaktiv.
class LibrarySnapshot {
  LibrarySnapshot(this.folders, this.notebooks) {
    for (final f in folders) {
      _folderById[f.id] = f;
    }
  }

  final List<Folder> folders;
  final List<Notebook> notebooks;
  final Map<String, Folder> _folderById = {};

  Folder? folder(String? id) => id == null ? null : _folderById[id];

  /// True, wenn der Ordner selbst oder ein Vorfahre im Papierkorb liegt.
  bool isFolderHidden(String? folderId) {
    var current = folder(folderId);
    var guard = 0;
    while (current != null && guard++ < 64) {
      if (current.deletedAt != null) return true;
      current = folder(current.parentId);
    }
    return false;
  }

  bool isNotebookLive(Notebook n) =>
      n.deletedAt == null && !isFolderHidden(n.folderId);

  bool isFolderLive(Folder f) => !isFolderHidden(f.id);

  List<Folder> childFolders(String? parentId) => folders
      .where((f) => f.parentId == parentId && f.deletedAt == null)
      .toList();

  List<Notebook> notebooksIn(String? folderId) => notebooks
      .where((n) => n.folderId == folderId && n.deletedAt == null)
      .toList();

  /// Pfad von der Wurzel bis einschließlich [folderId].
  List<Folder> pathTo(String? folderId) {
    final path = <Folder>[];
    var current = folder(folderId);
    var guard = 0;
    while (current != null && guard++ < 64) {
      path.insert(0, current);
      current = folder(current.parentId);
    }
    return path;
  }

  /// True, wenn [candidate] gleich [folderId] oder ein Nachfahre davon ist.
  bool isSelfOrDescendant(String candidate, String folderId) {
    var current = folder(candidate);
    var guard = 0;
    while (current != null && guard++ < 64) {
      if (current.id == folderId) return true;
      current = folder(current.parentId);
    }
    return false;
  }

  int itemCountIn(String folderId) =>
      childFolders(folderId).length + notebooksIn(folderId).length;

  List<Folder> get trashedFolders => folders
      .where((f) => f.deletedAt != null && !isFolderHidden(f.parentId))
      .toList();

  List<Notebook> get trashedNotebooks => notebooks
      .where((n) => n.deletedAt != null && !isFolderHidden(n.folderId))
      .toList();
}

/// Kapselt alle Schreib- und Lesezugriffe auf die Bibliothek.
class LibraryRepository {
  LibraryRepository(this.db);

  final AppDatabase db;

  /// Meldet Seiten, deren Inhalt (Striche/Elemente) gespeichert wurde.
  Stream<String> get contentChanges => _contentChanges.stream;
  final _contentChanges = StreamController<String>.broadcast();

  Stream<LibrarySnapshot> watchLibrary() {
    final foldersStream = db.select(db.folders).watch();
    final notebooksStream = db.select(db.notebooks).watch();
    return _combine(foldersStream, notebooksStream);
  }

  static Stream<LibrarySnapshot> _combine(
    Stream<List<Folder>> a,
    Stream<List<Notebook>> b,
  ) async* {
    List<Folder>? folders;
    List<Notebook>? notebooks;
    final controller = StreamController<LibrarySnapshot>();
    void emit() {
      if (folders != null && notebooks != null) {
        controller.add(LibrarySnapshot(folders!, notebooks!));
      }
    }

    final s1 = a.listen((v) {
      folders = v;
      emit();
    }, onError: controller.addError);
    final s2 = b.listen((v) {
      notebooks = v;
      emit();
    }, onError: controller.addError);
    controller.onCancel = () {
      s1.cancel();
      s2.cancel();
    };
    yield* controller.stream;
  }

  // ---------------------------------------------------------------- Ordner

  Future<String> createFolder(
    String name, {
    String? parentId,
    int? color,
  }) async {
    final now = DateTime.now();
    final id = _uuid.v4();
    await db
        .into(db.folders)
        .insert(
          FoldersCompanion.insert(
            id: id,
            name: name,
            parentId: Value(parentId),
            color: Value(color ?? kCoverColors[1].toARGB32()),
            createdAt: now,
            updatedAt: now,
          ),
        );
    return id;
  }

  Future<void> renameFolder(String id, String name) =>
      (db.update(db.folders)..where((f) => f.id.equals(id))).write(
        FoldersCompanion(name: Value(name), updatedAt: Value(DateTime.now())),
      );

  Future<void> setFolderColor(String id, int color) =>
      (db.update(db.folders)..where((f) => f.id.equals(id))).write(
        FoldersCompanion(color: Value(color), updatedAt: Value(DateTime.now())),
      );

  Future<void> setFolderFavorite(String id, bool favorite) =>
      (db.update(db.folders)..where((f) => f.id.equals(id))).write(
        FoldersCompanion(isFavorite: Value(favorite)),
      );

  Future<void> moveFolder(String id, String? newParentId) =>
      (db.update(db.folders)..where((f) => f.id.equals(id))).write(
        FoldersCompanion(
          parentId: Value(newParentId),
          updatedAt: Value(DateTime.now()),
        ),
      );

  Future<void> trashFolder(String id) =>
      (db.update(db.folders)..where((f) => f.id.equals(id))).write(
        FoldersCompanion(deletedAt: Value(DateTime.now())),
      );

  Future<void> restoreFolder(String id) async {
    final folder = await (db.select(
      db.folders,
    )..where((f) => f.id.equals(id))).getSingle();
    // Existiert der Elternordner nicht mehr oder liegt er im Papierkorb,
    // landet der Ordner auf der obersten Ebene.
    String? parentId = folder.parentId;
    if (parentId != null) {
      final parent = await (db.select(
        db.folders,
      )..where((f) => f.id.equals(parentId!))).getSingleOrNull();
      if (parent == null || parent.deletedAt != null) parentId = null;
    }
    await (db.update(db.folders)..where((f) => f.id.equals(id))).write(
      FoldersCompanion(deletedAt: const Value(null), parentId: Value(parentId)),
    );
  }

  /// Löscht einen Ordner samt Inhalt endgültig.
  Future<void> deleteFolderPermanently(String id) async {
    await db.transaction(() async {
      final children = await (db.select(
        db.folders,
      )..where((f) => f.parentId.equals(id))).get();
      for (final c in children) {
        await deleteFolderPermanently(c.id);
      }
      final books = await (db.select(
        db.notebooks,
      )..where((n) => n.folderId.equals(id))).get();
      for (final b in books) {
        await deleteNotebookPermanently(b.id);
      }
      await (db.delete(db.folders)..where((f) => f.id.equals(id))).go();
    });
  }

  // ----------------------------------------------------------- Notizbücher

  Future<String> createNotebook({
    required String title,
    String? folderId,
    CoverPattern coverPattern = CoverPattern.plain,
    int? coverColor,
    PaperTemplate template = PaperTemplate.lined,
    PaperFormat format = PaperFormat.a4Portrait,
    int paperColor = 0xFFFBF6EA,
    bool coverPage = false,
  }) async {
    final now = DateTime.now();
    final id = _uuid.v4();
    await db.transaction(() async {
      await db
          .into(db.notebooks)
          .insert(
            NotebooksCompanion.insert(
              id: id,
              title: title,
              folderId: Value(folderId),
              coverPattern: Value(coverPattern.index),
              coverColor: Value(coverColor ?? kCoverColors.first.toARGB32()),
              pageCount: Value(coverPage ? 2 : 1),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db
          .into(db.pages)
          .insert(
            PagesCompanion.insert(
              id: _uuid.v4(),
              notebookId: id,
              sortIndex: coverPage ? 1 : 0,
              template: Value(template.index),
              width: format.width,
              height: format.height,
              paperColor: Value(paperColor),
              updatedAt: now,
            ),
          );
      if (coverPage) {
        await db
            .into(db.pages)
            .insert(
              PagesCompanion.insert(
                id: _uuid.v4(),
                notebookId: id,
                sortIndex: 0,
                template: Value(PaperTemplate.cover.index),
                width: format.width,
                height: format.height,
                updatedAt: now,
              ),
            );
      }
    });
    return id;
  }

  Future<void> _updateNotebook(String id, NotebooksCompanion data) =>
      (db.update(db.notebooks)..where((n) => n.id.equals(id))).write(data);

  Future<void> renameNotebook(String id, String title) => _updateNotebook(
    id,
    NotebooksCompanion(title: Value(title), updatedAt: Value(DateTime.now())),
  );

  Future<void> setNotebookFavorite(String id, bool favorite) =>
      _updateNotebook(id, NotebooksCompanion(isFavorite: Value(favorite)));

  Future<void> setNotebookCover(String id, CoverPattern pattern, int color) =>
      _updateNotebook(
        id,
        NotebooksCompanion(
          coverPattern: Value(pattern.index),
          coverColor: Value(color),
        ),
      );

  Future<void> moveNotebook(String id, String? folderId) =>
      _updateNotebook(id, NotebooksCompanion(folderId: Value(folderId)));

  Future<void> markNotebookOpened(String id) =>
      _updateNotebook(id, NotebooksCompanion(openedAt: Value(DateTime.now())));

  Future<void> trashNotebook(String id) =>
      _updateNotebook(id, NotebooksCompanion(deletedAt: Value(DateTime.now())));

  Future<void> restoreNotebook(String id) async {
    final book = await (db.select(
      db.notebooks,
    )..where((n) => n.id.equals(id))).getSingle();
    String? folderId = book.folderId;
    if (folderId != null) {
      final folder = await (db.select(
        db.folders,
      )..where((f) => f.id.equals(folderId!))).getSingleOrNull();
      if (folder == null || folder.deletedAt != null) folderId = null;
    }
    await _updateNotebook(
      id,
      NotebooksCompanion(
        deletedAt: const Value(null),
        folderId: Value(folderId),
      ),
    );
  }

  Future<void> deleteNotebookPermanently(String id) async {
    await db.transaction(() async {
      await (db.delete(db.pages)..where((p) => p.notebookId.equals(id))).go();
      await (db.delete(db.pdfDocs)..where((p) => p.notebookId.equals(id))).go();
      await (db.delete(db.assets)..where((a) => a.notebookId.equals(id))).go();
      await (db.delete(db.notebooks)..where((n) => n.id.equals(id))).go();
    });
  }

  /// Dupliziert ein Notizbuch inklusive aller Seiten.
  Future<String> duplicateNotebook(
    String id, {
    required String titleSuffix,
  }) async {
    final newId = _uuid.v4();
    await db.transaction(() async {
      final book = await (db.select(
        db.notebooks,
      )..where((n) => n.id.equals(id))).getSingle();
      final now = DateTime.now();
      await db
          .into(db.notebooks)
          .insert(
            book.copyWith(
              id: newId,
              title: '${book.title} $titleSuffix',
              isFavorite: false,
              createdAt: now,
              updatedAt: now,
              openedAt: const Value(null),
            ),
          );
      final pdfIds = <String, String>{};
      final pdfs = await (db.select(
        db.pdfDocs,
      )..where((p) => p.notebookId.equals(id))).get();
      for (final d in pdfs) {
        final nid = _uuid.v4();
        pdfIds[d.id] = nid;
        await db
            .into(db.pdfDocs)
            .insert(d.copyWith(id: nid, notebookId: newId));
      }
      final assets = await (db.select(
        db.assets,
      )..where((a) => a.notebookId.equals(id))).get();
      for (final a in assets) {
        await db.into(db.assets).insert(a.copyWith(notebookId: newId));
      }
      final pages = await (db.select(
        db.pages,
      )..where((p) => p.notebookId.equals(id))).get();
      for (final p in pages) {
        await db
            .into(db.pages)
            .insert(
              p.copyWith(
                id: _uuid.v4(),
                notebookId: newId,
                pdfId: Value(p.pdfId == null ? null : pdfIds[p.pdfId]),
              ),
            );
      }
    });
    return newId;
  }

  // ------------------------------------------------------------ Papierkorb

  Future<void> emptyTrash() async {
    final folders = await (db.select(
      db.folders,
    )..where((f) => f.deletedAt.isNotNull())).get();
    for (final f in folders) {
      await deleteFolderPermanently(f.id);
    }
    final books = await (db.select(
      db.notebooks,
    )..where((n) => n.deletedAt.isNotNull())).get();
    for (final b in books) {
      await deleteNotebookPermanently(b.id);
    }
  }

  /// Entfernt Einträge, die länger als [age] im Papierkorb liegen.
  Future<void> purgeTrash({Duration age = const Duration(days: 30)}) async {
    final limit = DateTime.now().subtract(age);
    final folders = await (db.select(
      db.folders,
    )..where((f) => f.deletedAt.isSmallerThanValue(limit))).get();
    for (final f in folders) {
      await deleteFolderPermanently(f.id);
    }
    final books = await (db.select(
      db.notebooks,
    )..where((n) => n.deletedAt.isSmallerThanValue(limit))).get();
    for (final b in books) {
      await deleteNotebookPermanently(b.id);
    }
  }

  // ---------------------------------------------------------------- Seiten

  Stream<List<NotePage>> watchPages(String notebookId) =>
      (db.select(db.pages)
            ..where((p) => p.notebookId.equals(notebookId))
            ..orderBy([(p) => OrderingTerm.asc(p.sortIndex)]))
          .watch();

  /// Seiten ohne Inhalts-Blobs – für den Editor, damit Speichern eines
  /// Strichs nicht alle Seiteninhalte neu lädt.
  Stream<List<PageMeta>> watchPageMeta(String notebookId) {
    final p = db.pages;
    final query = db.selectOnly(p)
      ..addColumns([
        p.id,
        p.sortIndex,
        p.template,
        p.width,
        p.height,
        p.paperColor,
        p.pdfPageIndex,
        p.pdfId,
        p.bookmarked,
      ])
      ..where(p.notebookId.equals(notebookId))
      ..orderBy([OrderingTerm.asc(p.sortIndex)]);
    return query.watch().map(
      (rows) => [
        for (final r in rows)
          PageMeta(
            id: r.read(p.id)!,
            sortIndex: r.read(p.sortIndex)!,
            template: r.read(p.template)!,
            width: r.read(p.width)!,
            height: r.read(p.height)!,
            paperColor: r.read(p.paperColor)!,
            pdfPageIndex: r.read(p.pdfPageIndex),
            pdfId: r.read(p.pdfId),
            bookmarked: r.read(p.bookmarked) ?? false,
          ),
      ],
    );
  }

  Future<Uint8List?> loadPageStrokes(String pageId) async {
    final p = db.pages;
    final row =
        await (db.selectOnly(p)
              ..addColumns([p.strokes])
              ..where(p.id.equals(pageId)))
            .getSingleOrNull();
    return row?.read(p.strokes);
  }

  Future<void> savePageStrokes(String pageId, Uint8List data) =>
      (db.update(db.pages)..where((p) => p.id.equals(pageId))).write(
        PagesCompanion(
          strokes: Value(data),
          recognizedText: const Value(null),
          updatedAt: Value(DateTime.now()),
        ),
      );

  /// Striche und Elemente (Text, Bilder) einer Seite.
  Future<(Uint8List?, String?)> loadPageContent(String pageId) async {
    final p = db.pages;
    final row =
        await (db.selectOnly(p)
              ..addColumns([p.strokes, p.elements])
              ..where(p.id.equals(pageId)))
            .getSingleOrNull();
    return (row?.read(p.strokes), row?.read(p.elements));
  }

  Future<void> savePageContent(
    String pageId,
    Uint8List strokes,
    String? elements,
  ) async {
    await (db.update(db.pages)..where((p) => p.id.equals(pageId))).write(
      PagesCompanion(
        strokes: Value(strokes),
        elements: Value(elements),
        // Die Texterkennung muss die Seite neu lesen.
        recognizedText: const Value(null),
        updatedAt: Value(DateTime.now()),
      ),
    );
    _contentChanges.add(pageId);
  }

  // ------------------------------------------------- Texterkennung & Suche

  /// Nächste Seite, deren Inhalt noch nicht von der Texterkennung gelesen
  /// wurde (nur Seiten mit Tinte, Elementen oder PDF-Hintergrund).
  /// Seiten, die gerade bearbeitet werden ([quietFor]), kommen später dran.
  Future<NotePage?> nextPageToRecognize({
    Set<String> skip = const {},
    Duration quietFor = const Duration(seconds: 5),
  }) =>
      (db.select(db.pages)
            ..where(
              (p) =>
                  p.recognizedText.isNull() &
                  p.updatedAt.isSmallerOrEqualValue(
                    DateTime.now().subtract(quietFor),
                  ) &
                  (p.strokes.isNotNull() |
                      p.elements.isNotNull() |
                      p.pdfId.isNotNull()) &
                  p.id.isNotIn(skip),
            )
            ..orderBy([(p) => OrderingTerm.desc(p.updatedAt)])
            ..limit(1))
          .getSingleOrNull();

  /// Speichert das Ergebnis der Texterkennung – nur, wenn die Seite seitdem
  /// nicht verändert wurde. Liefert false, wenn das Ergebnis veraltet war.
  Future<bool> saveRecognizedText(
    String pageId,
    String text, {
    required DateTime seenUpdatedAt,
  }) async {
    final n =
        await (db.update(db.pages)..where(
              (p) =>
                  p.id.equals(pageId) &
                  p.updatedAt.equals(seenUpdatedAt) &
                  p.recognizedText.isNull(),
            ))
            .write(PagesCompanion(recognizedText: Value(text)));
    return n > 0;
  }

  /// Fortschritt der Texterkennung: (gelesen, insgesamt).
  Future<(int, int)> recognitionProgress() async {
    final p = db.pages;
    final hasContent =
        p.strokes.isNotNull() | p.elements.isNotNull() | p.pdfId.isNotNull();
    Future<int> count(Expression<bool> where) =>
        (db.selectOnly(p)
              ..addColumns([p.id.count()])
              ..where(where))
            .map((r) => r.read(p.id.count()) ?? 0)
            .getSingle();
    final total = await count(hasContent);
    final done = await count(hasContent & p.recognizedText.isNotNull());
    return (done, total);
  }

  /// Durchsuchbarer Text aller Seiten (ohne Striche/Bilder), optional nur
  /// eines Notizbuchs. Sortiert nach Notizbuch und Seitenreihenfolge.
  Future<List<PageText>> pageTexts({String? notebookId}) async {
    final p = db.pages;
    final q = db.selectOnly(p)
      ..addColumns([
        p.id,
        p.notebookId,
        p.sortIndex,
        p.elements,
        p.recognizedText,
      ])
      ..where(
        (p.elements.isNotNull() | p.recognizedText.isNotNull()) &
            (notebookId == null
                ? const Constant(true)
                : p.notebookId.equals(notebookId)),
      )
      ..orderBy([
        OrderingTerm.asc(p.notebookId),
        OrderingTerm.asc(p.sortIndex),
      ]);
    return q
        .map(
          (r) => PageText(
            pageId: r.read(p.id)!,
            notebookId: r.read(p.notebookId)!,
            sortIndex: r.read(p.sortIndex)!,
            elements: r.read(p.elements),
            recognized: r.read(p.recognizedText),
          ),
        )
        .get();
  }

  // ---------------------------------------------------------------- Bilder

  Future<String> addAsset(
    String notebookId,
    Uint8List data, {
    String mime = 'image/png',
  }) async {
    final id = _uuid.v4();
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            notebookId: notebookId,
            mime: Value(mime),
            data: data,
            createdAt: DateTime.now(),
          ),
        );
    return id;
  }

  Future<Uint8List?> loadAsset(String notebookId, String id) async {
    final row =
        await (db.select(db.assets)
              ..where((a) => a.notebookId.equals(notebookId) & a.id.equals(id)))
            .getSingleOrNull();
    return row?.data;
  }

  // ---------------------------------------------------------- Aufnahmen

  /// Speichert eine Audioaufnahme beim Notizbuch (als Anhang – damit ist sie
  /// auch in der Datensicherung). Die Dauer steckt in der ID.
  Future<String> addRecording(
    String notebookId,
    Uint8List data, {
    required String mime,
    required int durationMs,
  }) async {
    final id = 'rec_${durationMs}_${_uuid.v4()}';
    await db
        .into(db.assets)
        .insert(
          AssetsCompanion.insert(
            id: id,
            notebookId: notebookId,
            mime: Value(mime),
            data: data,
            createdAt: DateTime.now(),
          ),
        );
    return id;
  }

  /// Aufnahmen eines Notizbuchs, neueste zuerst (ohne die Audiodaten).
  Future<List<RecordingInfo>> listRecordings(String notebookId) async {
    final rows =
        await (db.selectOnly(db.assets)
              ..addColumns([db.assets.id, db.assets.mime, db.assets.createdAt])
              ..where(
                db.assets.notebookId.equals(notebookId) &
                    db.assets.mime.like('audio/%'),
              )
              ..orderBy([OrderingTerm.desc(db.assets.createdAt)]))
            .get();
    return [
      for (final r in rows)
        RecordingInfo(
          id: r.read(db.assets.id)!,
          mime: r.read(db.assets.mime)!,
          createdAt: r.read(db.assets.createdAt)!,
        ),
    ];
  }

  Future<void> deleteAsset(String notebookId, String id) => (db.delete(
    db.assets,
  )..where((a) => a.notebookId.equals(notebookId) & a.id.equals(id))).go();

  Future<void> touchNotebook(String id) =>
      _updateNotebook(id, NotebooksCompanion(updatedAt: Value(DateTime.now())));

  /// Hängt eine Seite an (Vorlage, Format und Farbe wie die letzte Seite).
  Future<String> addPage(String notebookId) async {
    final pages = await _pagesOf(notebookId);
    return insertPage(notebookId, index: pages.length);
  }

  Future<void> _updatePageCount(String notebookId) async {
    final count =
        await (db.selectOnly(db.pages)
              ..addColumns([db.pages.id.count()])
              ..where(db.pages.notebookId.equals(notebookId)))
            .map((r) => r.read(db.pages.id.count()) ?? 0)
            .getSingle();
    await _updateNotebook(
      notebookId,
      NotebooksCompanion(
        pageCount: Value(count),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<List<NotePage>> _pagesOf(String notebookId) =>
      (db.select(db.pages)
            ..where((p) => p.notebookId.equals(notebookId))
            ..orderBy([(p) => OrderingTerm.asc(p.sortIndex)]))
          .get();

  /// Schreibt die Reihenfolge 0..n-1 neu.
  Future<void> _renumber(List<String> ids) async {
    for (var i = 0; i < ids.length; i++) {
      await (db.update(db.pages)..where((p) => p.id.equals(ids[i]))).write(
        PagesCompanion(sortIndex: Value(i)),
      );
    }
  }

  /// Fügt eine leere Seite an Position [index] ein (Format/Vorlage wie
  /// [likePageId] bzw. wie angegeben).
  Future<String> insertPage(
    String notebookId, {
    required int index,
    String? likePageId,
    PaperTemplate? template,
    int? paperColor,
  }) async {
    final id = _uuid.v4();
    await db.transaction(() async {
      final pages = await _pagesOf(notebookId);
      NotePage? like;
      for (final p in pages) {
        if (p.id == likePageId) like = p;
      }
      like ??= pages.isEmpty
          ? null
          : pages[(index - 1).clamp(0, pages.length - 1)];
      if (like != null && like.template == PaperTemplate.cover.index) {
        // Nach der Titelseite: Stil der ersten normalen Seite übernehmen.
        for (final p in pages) {
          if (p.template != PaperTemplate.cover.index) {
            like = p;
            break;
          }
        }
      }
      final likeIsPdf =
          like?.pdfId != null || like?.template == PaperTemplate.cover.index;
      await db
          .into(db.pages)
          .insert(
            PagesCompanion.insert(
              id: id,
              notebookId: notebookId,
              sortIndex: 0,
              template: Value(
                template?.index ??
                    (likeIsPdf ? PaperTemplate.blank.index : like?.template) ??
                    PaperTemplate.lined.index,
              ),
              width: like?.width ?? PaperFormat.a4Portrait.width,
              height: like?.height ?? PaperFormat.a4Portrait.height,
              paperColor: Value(
                paperColor ??
                    (likeIsPdf ? null : like?.paperColor) ??
                    0xFFFFFFFF,
              ),
              updatedAt: DateTime.now(),
            ),
          );
      final ids = [for (final p in pages) p.id]
        ..insert(index.clamp(0, pages.length), id);
      await _renumber(ids);
      await _updatePageCount(notebookId);
    });
    return id;
  }

  /// Dupliziert eine Seite inklusive Tinte direkt dahinter.
  Future<String> duplicatePage(String pageId) async {
    final id = _uuid.v4();
    await db.transaction(() async {
      final page = await (db.select(
        db.pages,
      )..where((p) => p.id.equals(pageId))).getSingle();
      final pages = await _pagesOf(page.notebookId);
      await db
          .into(db.pages)
          .insert(page.copyWith(id: id, updatedAt: DateTime.now()));
      final ids = [for (final p in pages) p.id];
      ids.insert(ids.indexOf(pageId) + 1, id);
      await _renumber(ids);
      await _updatePageCount(page.notebookId);
    });
    return id;
  }

  /// Löscht eine Seite. Die letzte Seite eines Notizbuchs bleibt erhalten.
  Future<bool> deletePage(String pageId) async {
    return db.transaction(() async {
      final page = await (db.select(
        db.pages,
      )..where((p) => p.id.equals(pageId))).getSingle();
      final pages = await _pagesOf(page.notebookId);
      if (pages.length <= 1) return false;
      await (db.delete(db.pages)..where((p) => p.id.equals(pageId))).go();
      await _renumber([
        for (final p in pages)
          if (p.id != pageId) p.id,
      ]);
      await _updatePageCount(page.notebookId);
      return true;
    });
  }

  /// Stellt eine gelöschte Seite wieder her (für „Widerrufen“).
  Future<void> restorePage(NotePage page) async {
    await db.transaction(() async {
      final pages = await _pagesOf(page.notebookId);
      await db.into(db.pages).insert(page);
      final ids = [for (final p in pages) p.id]
        ..insert(page.sortIndex.clamp(0, pages.length), page.id);
      await _renumber(ids);
      await _updatePageCount(page.notebookId);
    });
  }

  Future<NotePage> getPage(String pageId) =>
      (db.select(db.pages)..where((p) => p.id.equals(pageId))).getSingle();

  Future<List<NotePage>> getPages(String notebookId) => _pagesOf(notebookId);

  Future<void> reorderPages(String notebookId, List<String> orderedIds) =>
      db.transaction(() async {
        await _renumber(orderedIds);
        await _updateNotebook(
          notebookId,
          NotebooksCompanion(updatedAt: Value(DateTime.now())),
        );
      });

  /// Ändert Vorlage/Papierfarbe (PDF-Seiten bleiben unverändert).
  /// Setzt bzw. entfernt das Lesezeichen einer Seite.
  Future<void> setPageBookmark(String pageId, bool bookmarked) =>
      (db.update(db.pages)..where((p) => p.id.equals(pageId))).write(
        PagesCompanion(
          bookmarked: Value(bookmarked),
          updatedAt: Value(DateTime.now()),
        ),
      );

  /// Dreht eine (nicht-PDF-)Seite zwischen Hoch- und Querformat. Inhalte
  /// bleiben an ihrer Stelle.
  Future<void> rotatePage(String pageId) async {
    final page = await getPage(pageId);
    if (page.pdfId != null) return;
    await (db.update(db.pages)..where((p) => p.id.equals(pageId))).write(
      PagesCompanion(
        width: Value(page.height),
        height: Value(page.width),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  Future<void> setPageStyle(
    List<String> pageIds, {
    required PaperTemplate template,
    required int paperColor,
  }) =>
      (db.update(
        db.pages,
      )..where((p) => p.id.isIn(pageIds) & p.pdfId.isNull())).write(
        PagesCompanion(
          template: Value(template.index),
          paperColor: Value(paperColor),
          updatedAt: Value(DateTime.now()),
        ),
      );

  // ------------------------------------------------------------------ PDF

  Future<Uint8List?> loadPdf(String pdfId) async {
    final row = await (db.select(
      db.pdfDocs,
    )..where((p) => p.id.equals(pdfId))).getSingleOrNull();
    return row?.data;
  }

  /// Hängt die Seiten eines PDFs an ein Notizbuch an (ab [atIndex], sonst ans Ende).
  Future<void> addPdfPages(
    String notebookId, {
    required String name,
    required Uint8List data,
    required List<Size> pageSizes,
    int? atIndex,
  }) async {
    await db.transaction(() async {
      final pdfId = _uuid.v4();
      final now = DateTime.now();
      await db
          .into(db.pdfDocs)
          .insert(
            PdfDocsCompanion.insert(
              id: pdfId,
              notebookId: notebookId,
              name: name,
              data: data,
              createdAt: now,
            ),
          );
      final pages = await _pagesOf(notebookId);
      final ids = [for (final p in pages) p.id];
      var at = (atIndex ?? ids.length).clamp(0, ids.length);
      for (var i = 0; i < pageSizes.length; i++) {
        final id = _uuid.v4();
        await db
            .into(db.pages)
            .insert(
              PagesCompanion.insert(
                id: id,
                notebookId: notebookId,
                sortIndex: 0,
                template: Value(PaperTemplate.blank.index),
                width: pageSizes[i].width,
                height: pageSizes[i].height,
                pdfPageIndex: Value(i),
                pdfId: Value(pdfId),
                updatedAt: now,
              ),
            );
        ids.insert(at++, id);
      }
      await _renumber(ids);
      await _updatePageCount(notebookId);
    });
  }

  /// Neues Notizbuch aus einem PDF.
  Future<String> createNotebookFromPdf({
    required String title,
    String? folderId,
    required Uint8List data,
    required List<Size> pageSizes,
    int? coverColor,
  }) async {
    final id = await createNotebook(
      title: title,
      folderId: folderId,
      coverColor: coverColor,
      template: PaperTemplate.blank,
    );
    final first = (await _pagesOf(id)).first;
    await db.transaction(() async {
      await (db.delete(db.pages)..where((p) => p.id.equals(first.id))).go();
      await addPdfPages(id, name: title, data: data, pageSizes: pageSizes);
    });
    return id;
  }

  Stream<Notebook?> watchNotebook(String id) => (db.select(
    db.notebooks,
  )..where((n) => n.id.equals(id))).watchSingleOrNull();
}

/// Seiten-Metadaten ohne Inhalt.
class PageMeta {
  const PageMeta({
    required this.id,
    required this.sortIndex,
    required this.template,
    required this.width,
    required this.height,
    required this.paperColor,
    this.pdfPageIndex,
    this.pdfId,
    this.bookmarked = false,
  });

  final bool bookmarked;

  bool get isPdf => pdfId != null && pdfPageIndex != null;

  final String id;
  final int sortIndex;
  final int template;
  final double width;
  final double height;
  final int paperColor;
  final int? pdfPageIndex;
  final String? pdfId;
}

/// Text einer Seite für die Suche.
class PageText {
  const PageText({
    required this.pageId,
    required this.notebookId,
    required this.sortIndex,
    this.elements,
    this.recognized,
  });

  final String pageId;
  final String notebookId;
  final int sortIndex;
  final String? elements;
  final String? recognized;
}

/// Eine gespeicherte Audioaufnahme.
class RecordingInfo {
  const RecordingInfo({
    required this.id,
    required this.mime,
    required this.createdAt,
  });
  final String id;
  final String mime;
  final DateTime createdAt;

  /// Dauer aus der ID (`rec_<ms>_<uuid>`).
  Duration get duration {
    final parts = id.split('_');
    final ms = parts.length > 2 ? int.tryParse(parts[1]) : null;
    return Duration(milliseconds: ms ?? 0);
  }
}
