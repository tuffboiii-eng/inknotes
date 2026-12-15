import 'dart:async';

import 'package:drift/drift.dart';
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
    int paperColor = 0xFFFFFFFF,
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
              pageCount: const Value(1),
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
              sortIndex: 0,
              template: Value(template.index),
              width: format.width,
              height: format.height,
              paperColor: Value(paperColor),
              updatedAt: now,
            ),
          );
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
      final pages = await (db.select(
        db.pages,
      )..where((p) => p.notebookId.equals(id))).get();
      for (final p in pages) {
        await db
            .into(db.pages)
            .insert(p.copyWith(id: _uuid.v4(), notebookId: newId));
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
      ..addColumns([p.id, p.sortIndex, p.template, p.width, p.height, p.paperColor, p.pdfPageIndex])
      ..where(p.notebookId.equals(notebookId))
      ..orderBy([OrderingTerm.asc(p.sortIndex)]);
    return query.watch().map((rows) => [
          for (final r in rows)
            PageMeta(
              id: r.read(p.id)!,
              sortIndex: r.read(p.sortIndex)!,
              template: r.read(p.template)!,
              width: r.read(p.width)!,
              height: r.read(p.height)!,
              paperColor: r.read(p.paperColor)!,
              pdfPageIndex: r.read(p.pdfPageIndex),
            ),
        ]);
  }

  Future<Uint8List?> loadPageStrokes(String pageId) async {
    final p = db.pages;
    final row = await (db.selectOnly(p)
          ..addColumns([p.strokes])
          ..where(p.id.equals(pageId)))
        .getSingleOrNull();
    return row?.read(p.strokes);
  }

  Future<void> savePageStrokes(String pageId, Uint8List data) =>
      (db.update(db.pages)..where((p) => p.id.equals(pageId))).write(
          PagesCompanion(strokes: Value(data), updatedAt: Value(DateTime.now())));

  Future<void> touchNotebook(String id) =>
      _updateNotebook(id, NotebooksCompanion(updatedAt: Value(DateTime.now())));

  /// Hängt eine Seite an (Vorlage, Format und Farbe wie die letzte Seite).
  Future<String> addPage(String notebookId) async {
    final id = _uuid.v4();
    await db.transaction(() async {
      final pages = await (db.select(db.pages)
            ..where((p) => p.notebookId.equals(notebookId))
            ..orderBy([(p) => OrderingTerm.desc(p.sortIndex)])
            ..limit(1))
          .get();
      final last = pages.isEmpty ? null : pages.first;
      await db.into(db.pages).insert(PagesCompanion.insert(
            id: id,
            notebookId: notebookId,
            sortIndex: (last?.sortIndex ?? -1) + 1,
            template: Value(last?.template ?? PaperTemplate.lined.index),
            width: last?.width ?? PaperFormat.a4Portrait.width,
            height: last?.height ?? PaperFormat.a4Portrait.height,
            paperColor: Value(last?.paperColor ?? 0xFFFFFFFF),
            updatedAt: DateTime.now(),
          ));
      final count = await (db.selectOnly(db.pages)
            ..addColumns([db.pages.id.count()])
            ..where(db.pages.notebookId.equals(notebookId)))
          .map((r) => r.read(db.pages.id.count()) ?? 0)
          .getSingle();
      await _updateNotebook(notebookId,
          NotebooksCompanion(pageCount: Value(count), updatedAt: Value(DateTime.now())));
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
  });

  final String id;
  final int sortIndex;
  final int template;
  final double width;
  final double height;
  final int paperColor;
  final int? pdfPageIndex;
}
