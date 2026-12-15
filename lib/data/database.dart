import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

/// Ordner – beliebig tief verschachtelbar über [parentId].
class Folders extends Table {
  TextColumn get id => text()();
  TextColumn get parentId => text().nullable()();
  TextColumn get name => text()();
  IntColumn get color => integer().withDefault(const Constant(0xFF3E6FD8))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// Gesetzt = im Papierkorb.
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Notizbücher (Metadaten). Seiteninhalte liegen in [Pages].
class Notebooks extends Table {
  TextColumn get id => text()();
  TextColumn get folderId => text().nullable()();
  TextColumn get title => text()();
  IntColumn get coverPattern => integer().withDefault(const Constant(0))();
  IntColumn get coverColor =>
      integer().withDefault(const Constant(0xFF2F3B52))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  IntColumn get pageCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get openedAt => dateTime().nullable()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Eine Seite eines Notizbuchs.
@DataClassName('NotePage')
class Pages extends Table {
  TextColumn get id => text()();
  TextColumn get notebookId =>
      text().references(Notebooks, #id, onDelete: KeyAction.cascade)();
  IntColumn get sortIndex => integer()();
  IntColumn get template => integer().withDefault(const Constant(0))();
  RealColumn get width => real()();
  RealColumn get height => real()();
  IntColumn get paperColor =>
      integer().withDefault(const Constant(0xFFFFFFFF))();

  /// Bei PDF-Seiten: Seitenindex im Quell-PDF (Phase 3).
  IntColumn get pdfPageIndex => integer().nullable()();

  /// Serialisierte Striche (Phase 2).
  BlobColumn get strokes => blob().nullable()();

  /// Textboxen, Bilder, Sticker als JSON (Phase 4).
  TextColumn get elements => text().nullable()();

  /// Erkannter Handschrift-Text für die Suche (Phase 5).
  TextColumn get recognizedText => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Folders, Notebooks, Pages])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  AppDatabase.defaults()
    : super(
        driftDatabase(
          name: 'inknotes',
          web: DriftWebOptions(
            sqlite3Wasm: Uri.parse('sqlite3.wasm'),
            driftWorker: Uri.parse('drift_worker.js'),
          ),
        ),
      );

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
