import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:drift/drift.dart';

import '../../data/database.dart';

/// Datensicherung der ganzen Bibliothek als ZIP-Datei.
///
/// Aufbau:
/// - `inknotes-backup.json` – Ordner, Notizbücher, Seiten (ohne Binärdaten)
///   sowie Verzeichnisse der PDFs und Bilder
/// - `ink/<seite>.ink` – Striche einer Seite (Binärformat INK1)
/// - `pdf/<id>.pdf` – importierte PDFs
/// - `img/<notizbuch>/<id>` – eingefügte Bilder
///
/// Die Datei enthält nur eigene Daten und lässt sich auf einem anderen Gerät
/// (oder nach einer Neuinstallation) wiederherstellen.
const backupManifestName = 'inknotes-backup.json';
const backupFormat = 'inknotes-backup';
const backupVersion = 1;

/// Ergebnis einer Wiederherstellung.
class RestoreResult {
  const RestoreResult({
    required this.notebooks,
    required this.folders,
    required this.skipped,
  });

  /// Neu angelegte Notizbücher und Ordner.
  final int notebooks;
  final int folders;

  /// Übersprungene Notizbücher (gab es schon).
  final int skipped;
}

class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;
  @override
  String toString() => 'BackupFormatException: $message';
}

/// Erstellt die Sicherung aller Inhalte (inklusive Papierkorb).
Future<Uint8List> createBackup(AppDatabase db, {DateTime? now}) async {
  final archive = Archive();
  void add(String name, List<int> bytes) =>
      archive.addFile(ArchiveFile.bytes(name, bytes));

  final folders = await db.select(db.folders).get();
  final notebooks = await db.select(db.notebooks).get();
  final pages = await db.select(db.pages).get();

  final pageJson = <Map<String, dynamic>>[];
  for (final p in pages) {
    final strokes = p.strokes;
    if (strokes != null && strokes.isNotEmpty) add('ink/${p.id}.ink', strokes);
    pageJson.add(p.copyWith(strokes: const Value(null)).toJson());
  }

  // PDFs und Bilder einzeln laden, damit nicht alles gleichzeitig im
  // Speicher liegt.
  final pdfJson = <Map<String, dynamic>>[];
  final pdfIds = await (db.selectOnly(
    db.pdfDocs,
  )..addColumns([db.pdfDocs.id])).map((r) => r.read(db.pdfDocs.id)!).get();
  for (final id in pdfIds) {
    final d = await (db.select(
      db.pdfDocs,
    )..where((t) => t.id.equals(id))).getSingle();
    add('pdf/${d.id}.pdf', d.data);
    pdfJson.add({
      'id': d.id,
      'notebookId': d.notebookId,
      'name': d.name,
      'createdAt': d.createdAt.millisecondsSinceEpoch,
    });
  }

  final assetJson = <Map<String, dynamic>>[];
  final assetKeys =
      await (db.selectOnly(db.assets)
            ..addColumns([db.assets.notebookId, db.assets.id]))
          .map((r) => (r.read(db.assets.notebookId)!, r.read(db.assets.id)!))
          .get();
  for (final (nb, id) in assetKeys) {
    final a = await (db.select(
      db.assets,
    )..where((t) => t.notebookId.equals(nb) & t.id.equals(id))).getSingle();
    add('img/$nb/$id', a.data);
    assetJson.add({
      'id': a.id,
      'notebookId': a.notebookId,
      'mime': a.mime,
      'createdAt': a.createdAt.millisecondsSinceEpoch,
    });
  }

  final manifest = {
    'format': backupFormat,
    'version': backupVersion,
    'schema': db.schemaVersion,
    'createdAt': (now ?? DateTime.now()).toIso8601String(),
    'folders': [for (final f in folders) f.toJson()],
    'notebooks': [for (final n in notebooks) n.toJson()],
    'pages': pageJson,
    'pdfs': pdfJson,
    'assets': assetJson,
  };
  add(backupManifestName, utf8.encode(jsonEncode(manifest)));

  return Uint8List.fromList(ZipEncoder().encode(archive));
}

/// Stellt eine Sicherung wieder her. Vorhandene Inhalte bleiben unverändert:
/// Notizbücher und Ordner, die es (mit derselben ID) schon gibt, werden
/// übersprungen – so kann man eine Sicherung gefahrlos mehrfach einspielen.
Future<RestoreResult> restoreBackup(AppDatabase db, Uint8List zip) async {
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(zip);
  } catch (_) {
    throw const BackupFormatException('Keine ZIP-Datei');
  }
  final manifestFile = archive.findFile(backupManifestName);
  if (manifestFile == null) {
    throw const BackupFormatException('Keine InkNotes-Sicherung');
  }
  final manifest =
      jsonDecode(utf8.decode(manifestFile.content)) as Map<String, dynamic>;
  if (manifest['format'] != backupFormat ||
      (manifest['version'] as num? ?? 0) > backupVersion) {
    throw const BackupFormatException('Unbekanntes Format');
  }

  Uint8List? bytes(String name) {
    final f = archive.findFile(name);
    return f == null ? null : Uint8List.fromList(f.content);
  }

  List<Map<String, dynamic>> list(String key) => [
    for (final e in (manifest[key] as List? ?? const []))
      Map<String, dynamic>.from(e as Map),
  ];

  var newFolders = 0, newNotebooks = 0, skipped = 0;
  await db.transaction(() async {
    final existingFolders = (await db.select(db.folders).get())
        .map((f) => f.id)
        .toSet();
    final existingNotebooks = (await db.select(db.notebooks).get())
        .map((n) => n.id)
        .toSet();

    for (final j in list('folders')) {
      final f = Folder.fromJson(j);
      if (existingFolders.contains(f.id)) continue;
      await db.into(db.folders).insert(f);
      newFolders++;
    }

    final restored = <String>{};
    for (final j in list('notebooks')) {
      final n = Notebook.fromJson(j);
      if (existingNotebooks.contains(n.id)) {
        skipped++;
        continue;
      }
      await db.into(db.notebooks).insert(n);
      restored.add(n.id);
      newNotebooks++;
    }

    for (final j in list('pdfs')) {
      final nb = j['notebookId'] as String;
      final data = bytes('pdf/${j['id']}.pdf');
      if (!restored.contains(nb) || data == null) continue;
      await db
          .into(db.pdfDocs)
          .insert(
            PdfDoc(
              id: j['id'] as String,
              notebookId: nb,
              name: j['name'] as String? ?? '',
              data: data,
              createdAt: DateTime.fromMillisecondsSinceEpoch(
                (j['createdAt'] as num? ?? 0).toInt(),
              ),
            ),
          );
    }

    for (final j in list('assets')) {
      final nb = j['notebookId'] as String;
      final data = bytes('img/$nb/${j['id']}');
      if (!restored.contains(nb) || data == null) continue;
      await db
          .into(db.assets)
          .insert(
            Asset(
              id: j['id'] as String,
              notebookId: nb,
              mime: j['mime'] as String? ?? 'image/png',
              data: data,
              createdAt: DateTime.fromMillisecondsSinceEpoch(
                (j['createdAt'] as num? ?? 0).toInt(),
              ),
            ),
          );
    }

    for (final j in list('pages')) {
      // Sicherungen von vor Version 1.1 kennen noch keine Lesezeichen.
      j.putIfAbsent('bookmarked', () => false);
      final p = NotePage.fromJson(j);
      if (!restored.contains(p.notebookId)) continue;
      await db
          .into(db.pages)
          .insert(p.copyWith(strokes: Value(bytes('ink/${p.id}.ink'))));
    }
  });

  return RestoreResult(
    notebooks: newNotebooks,
    folders: newFolders,
    skipped: skipped,
  );
}

/// Dateiname wie „InkNotes-Backup-2026-12-15.zip“.
String backupFileName(DateTime now) {
  String two(int v) => v.toString().padLeft(2, '0');
  return 'InkNotes-Backup-${now.year}-${two(now.month)}-${two(now.day)}.zip';
}
