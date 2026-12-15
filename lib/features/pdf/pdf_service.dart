import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../data/database.dart';
import '../../data/library_repository.dart';
import '../../models/enums.dart';
import '../editor/elements/page_element.dart';
import '../editor/ink/stroke.dart';
import '../editor/ink/stroke_renderer.dart';
import '../paper/paper_painter.dart';
import 'raster/pdf_raster.dart';

/// Eine ausgewählte PDF-Datei.
class PickedPdf {
  PickedPdf(this.name, this.bytes);
  final String name;
  final Uint8List bytes;

  String get title {
    final n = name.trim();
    return n.toLowerCase().endsWith('.pdf') ? n.substring(0, n.length - 4) : n;
  }
}

/// Öffnet die Dateiauswahl (Dateien-App auf dem iPad) für ein PDF.
Future<PickedPdf?> pickPdf() async {
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: const ['pdf'],
  );
  if (files.isEmpty) return null;
  final f = files.first;
  return PickedPdf(f.name, await f.readAsBytes());
}

/// Bild aus Fotos/Dateien wählen (ohne zusätzliche iOS-Berechtigungen).
Future<Uint8List?> pickImage() async {
  final files = await FilePicker.pickFiles(type: FileType.image);
  if (files.isEmpty) return null;
  return files.first.readAsBytes();
}

/// Liest die Seitengrößen (in Punkt) eines PDFs.
Future<List<Size>> readPdfPageSizes(Uint8List bytes) => pdfPageSizes(bytes);

/// Rastert PDF-Seiten für die Anzeige und hält die zuletzt benutzten Bilder.
class PdfPageCache {
  PdfPageCache(this.repo);
  final LibraryRepository repo;

  final Map<String, Future<Uint8List?>> _docs = {};
  final Map<String, ui.Image> _images = {};
  final Map<String, Future<ui.Image?>> _pending = {};
  final List<String> _lru = [];
  static const _maxImages = 14;

  String _key(String pdfId, int page, int bucket) => '$pdfId#$page@$bucket';

  /// Liefert ein schon vorhandenes Bild (beliebiger Auflösung, die beste zuerst).
  ui.Image? best(String pdfId, int page) {
    for (final b in const [4, 2, 1]) {
      final img = _images[_key(pdfId, page, b)];
      if (img != null) return img;
    }
    return null;
  }

  ui.Image? exact(String pdfId, int page, int bucket) =>
      _images[_key(pdfId, page, bucket)];

  /// Rendert eine Seite mit `bucket × 72 dpi` (1 = Vorschau, 2 = normal, 4 = Zoom).
  Future<ui.Image?> render(String pdfId, int page, int bucket) {
    final key = _key(pdfId, page, bucket);
    final done = _images[key];
    if (done != null) {
      _touch(key);
      return Future.value(done);
    }
    return _pending[key] ??= () async {
      try {
        final bytes = await (_docs[pdfId] ??= repo.loadPdf(pdfId));
        if (bytes == null) return null;
        // Immer nur eine Seite gleichzeitig rastern (pdf.js verträgt parallele
        // Aufträge schlecht, und so bleibt die Oberfläche flüssig).
        final previous = _queue;
        final turn = Completer<void>();
        _queue = turn.future;
        await previous;
        try {
          return await _raster(key, pdfId, bytes, page, bucket);
        } finally {
          turn.complete();
        }
      } catch (e, st) {
        debugPrint('PDF render failed: $e\n$st');
        return null;
      } finally {
        _pending.remove(key);
      }
    }();
  }

  Future<void> _queue = Future.value();

  Future<ui.Image?> _raster(
    String key,
    String pdfId,
    Uint8List bytes,
    int page,
    int bucket,
  ) async {
    final img = await rasterPdfPage(pdfId, bytes, page, bucket.toDouble());
    if (img == null) return null;
    _images[key] = img;
    _touch(key);
    return img;
  }

  void _touch(String key) {
    _lru
      ..remove(key)
      ..add(key);
    while (_lru.length > _maxImages) {
      _images.remove(_lru.removeAt(0));
    }
  }
}

// ---------------------------------------------------------------- Export

/// Zeichnet eine komplette Seite (Papier/PDF + Tinte) als Bild.
Future<ui.Image> renderPageImage({
  required NotePage page,
  required List<Stroke> strokes,
  required PlannerLabels labels,
  ui.Image? pdfImage,
  double scale = 3,
  CoverStyle? cover,
  List<PageElement> elements = const [],
  Map<String, ui.Image> images = const {},
  bool paper = true,
}) async {
  final size = Size(page.width, page.height);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(scale);
  if (pdfImage != null || !paper) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
  }
  if (pdfImage != null) {
    canvas.drawImageRect(
      pdfImage,
      Offset.zero & Size(pdfImage.width.toDouble(), pdfImage.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.high,
    );
  } else if (paper) {
    final template = PaperTemplate
        .values[page.template.clamp(0, PaperTemplate.values.length - 1)];
    PaperPainter(
      template: template,
      pageSize: size,
      paperColor: Color(page.paperColor),
      labels: labels,
      cover: cover,
    ).paint(canvas, size);
  }
  paintElements(canvas, elements, (id) => images[id]);
  paintStrokes(canvas, strokes, pageRect: Offset.zero & size);
  final picture = recorder.endRecording();
  return picture.toImage(
    (size.width * scale).round(),
    (size.height * scale).round(),
  );
}

Future<Uint8List> _png(ui.Image img) async {
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<ui.Image?> _pdfImageFor(
  NotePage p,
  PdfPageCache cache,
  int bucket,
) async {
  if (p.pdfId == null || p.pdfPageIndex == null) return null;
  return cache.render(p.pdfId!, p.pdfPageIndex!, bucket);
}

/// Exportiert eine Seite als PNG.
Future<Uint8List> exportPagePng(
  NotePage page,
  PdfPageCache cache,
  PlannerLabels labels, {
  CoverStyle? cover,
}) async {
  final elements = decodeElements(page.elements);
  final images = await loadElementImages(page.notebookId, elements, cache.repo);
  try {
    final img = await renderPageImage(
      page: page,
      strokes: decodeStrokes(page.strokes),
      labels: labels,
      pdfImage: await _pdfImageFor(page, cache, 4),
      cover: cover,
      elements: elements,
      images: images,
    );
    return await _png(img);
  } finally {
    for (final i in images.values) {
      i.dispose();
    }
  }
}

/// Lädt die Bilder einer Seite (Export, Texterkennung).
Future<Map<String, ui.Image>> loadElementImages(
  String notebookId,
  List<PageElement> elements,
  LibraryRepository repo,
) async {
  final out = <String, ui.Image>{};
  for (final e in elements) {
    if (e is! ImageElement || out.containsKey(e.assetId)) continue;
    final bytes = await repo.loadAsset(notebookId, e.assetId);
    if (bytes == null) continue;
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      out[e.assetId] = (await codec.getNextFrame()).image;
    } catch (_) {}
  }
  return out;
}

/// Exportiert Seiten als PDF. Jede Seite wird in hoher Auflösung (≈ 216 dpi)
/// eingebettet, so sehen Papier, PDF-Hintergrund und Tinte exakt wie in der
/// App aus.
Future<Uint8List> exportPdf(
  List<NotePage> pages,
  PdfPageCache cache,
  PlannerLabels labels, {
  String title = '',
  CoverStyle? cover,
  void Function(int done, int total)? onProgress,
}) async {
  final doc = pw.Document(title: title, creator: 'InkNotes');
  for (var i = 0; i < pages.length; i++) {
    final p = pages[i];
    final png = await exportPagePng(p, cache, labels, cover: cover);
    final format = PdfPageFormat(p.width, p.height);
    doc.addPage(
      pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.fill),
      ),
    );
    onProgress?.call(i + 1, pages.length);
    // UI kurz atmen lassen
    await Future<void>.delayed(Duration.zero);
  }
  return doc.save();
}

/// Öffnet das Teilen-Menü (iPad: „Teilen“-Blatt mit „In Dateien sichern“ usw.).
Future<void> shareFile(
  BuildContext context, {
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(bytes, name: fileName, mimeType: mimeType)],
      fileNameOverrides: [fileName],
      sharePositionOrigin: origin,
      downloadFallbackEnabled: true,
    ),
  );
}

/// Macht aus einem Titel einen gültigen Dateinamen.
String safeFileName(String title, String ext) {
  var n = title.replaceAll(RegExp(r'[\\/:*?"<>|]+'), '-').trim();
  if (n.isEmpty) n = 'InkNotes';
  return '$n.$ext';
}
