import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/library_repository.dart';
import '../../data/providers.dart';
import '../editor/elements/page_element.dart';
import '../editor/ink/stroke.dart';
import '../paper/paper_painter.dart';
import '../pdf/pdf_service.dart';
import 'page_text.dart';

/// Eine von der Texterkennung gefundene Zeile (relativ zur Bildgröße, 0…1).
class RecognizedLine {
  const RecognizedLine(this.text, this.box);
  final String text;
  final Rect box;
}

/// Texterkennung über die native iPad-App (Apple Vision, auf dem Gerät).
/// Im Browser nicht verfügbar – dort sind nur getippte Texte durchsuchbar.
class TextRecognizer {
  const TextRecognizer();

  static const _channel = MethodChannel('inknotes/ocr');

  Future<bool> get isAvailable async {
    if (kIsWeb) return false;
    try {
      return await _channel.invokeMethod<bool>('isAvailable') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<List<RecognizedLine>> recognize(
    Uint8List png, {
    List<String> languages = const ['de-DE', 'en-US'],
  }) async {
    final raw = await _channel.invokeListMethod<Object?>('recognize', {
      'png': png,
      'languages': languages,
    });
    final out = <RecognizedLine>[];
    for (final e in raw ?? const []) {
      if (e is! Map) continue;
      final text = (e['text'] as String? ?? '').trim();
      if (text.isEmpty) continue;
      double n(String k) => (e[k] as num? ?? 0).toDouble();
      out.add(
        RecognizedLine(text, Rect.fromLTWH(n('x'), n('y'), n('w'), n('h'))),
      );
    }
    return out;
  }
}

/// Status der Texterkennung für die Einstellungen.
class IndexStatus {
  const IndexStatus({this.available = false, this.done = 0, this.total = 0});
  final bool available;
  final int done;
  final int total;
  bool get busy => available && done < total;
}

/// Liest im Hintergrund nach und nach alle Seiten mit Inhalt und speichert den
/// erkannten Text (Handschrift, PDF-Text, Text in Bildern) für die Suche.
///
/// Seiten werden erst gelesen, wenn sie ein paar Sekunden nicht verändert
/// wurden; jede Änderung macht das Ergebnis ungültig und die Seite kommt
/// später erneut dran.
class TextIndexer {
  TextIndexer(this.repo, {this.recognizer = const TextRecognizer()});

  final LibraryRepository repo;
  final TextRecognizer recognizer;

  final status = ValueNotifier(const IndexStatus());

  late final PdfPageCache _pdf = PdfPageCache(repo);
  StreamSubscription<String>? _sub;
  Timer? _timer;
  bool _started = false;
  bool _running = false;
  bool _rerun = false;
  bool _disposed = false;
  final Set<String> _changed = {};
  final Set<String> _failed = {};

  /// Bevorzugte Sprachen (die App-Sprache zuerst).
  List<String> languages = const ['de-DE', 'en-US'];

  static const _quiet = Duration(seconds: 5);

  Future<void> start() async {
    if (_started) return;
    _started = true;
    if (!await recognizer.isAvailable || _disposed) return;
    status.value = const IndexStatus(available: true);
    _sub = repo.contentChanges.listen((id) {
      _changed.add(id);
      _failed.remove(id);
      _schedule(_quiet + const Duration(seconds: 1));
    });
    _schedule(const Duration(seconds: 2));
  }

  void _schedule(Duration delay) {
    if (_disposed) return;
    _timer?.cancel();
    _timer = Timer(delay, _run);
  }

  Future<void> _run() async {
    if (_running) {
      _rerun = true;
      return;
    }
    _running = true;
    try {
      await _updateStatus();
      while (!_disposed) {
        final page = await repo.nextPageToRecognize(
          skip: _failed,
          quietFor: _quiet,
        );
        if (page == null) break;
        _changed.remove(page.id);
        List<TextLine>? lines;
        try {
          lines = await _recognize(page);
        } catch (e) {
          debugPrint('Texterkennung fehlgeschlagen (${page.id}): $e');
          _failed.add(page.id);
        }
        if (lines != null && !_changed.contains(page.id)) {
          await repo.saveRecognizedText(
            page.id,
            encodeRecognized(lines),
            seenUpdatedAt: page.updatedAt,
          );
        }
        await _updateStatus();
        // Der Oberfläche Luft lassen.
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    } catch (e) {
      debugPrint('Texterkennung angehalten: $e');
    } finally {
      _running = false;
      if (_rerun) {
        _rerun = false;
        _schedule(const Duration(seconds: 1));
      }
    }
  }

  Future<void> _updateStatus() async {
    if (_disposed) return;
    final (done, total) = await repo.recognitionProgress();
    status.value = IndexStatus(available: true, done: done, total: total);
  }

  /// Rendert die Seite ohne Linienpapier (stört die Erkennung) und ohne
  /// getippte Textboxen (die werden direkt durchsucht).
  Future<List<TextLine>> _recognize(NotePage page) async {
    final strokes = decodeStrokes(page.strokes);
    final elements = [
      for (final e in decodeElements(page.elements))
        if (e is ImageElement) e,
    ];
    final pdf = page.pdfId != null && page.pdfPageIndex != null;
    if (strokes.isEmpty && elements.isEmpty && !pdf) return const [];

    final images = await loadElementImages(page.notebookId, elements, repo);
    try {
      final pdfImage = pdf
          ? await _pdf.render(page.pdfId!, page.pdfPageIndex!, 2)
          : null;
      final scale = (2000 / math.max(page.width, page.height)).clamp(1.0, 4.0);
      final img = await renderPageImage(
        page: page,
        strokes: strokes,
        labels: const PlannerLabels(),
        pdfImage: pdfImage,
        scale: scale,
        elements: elements,
        images: images,
        paper: false,
      );
      final ByteData? data;
      try {
        data = await img.toByteData(format: ui.ImageByteFormat.png);
      } finally {
        img.dispose();
      }
      if (data == null) return const [];
      final found = await recognizer.recognize(
        data.buffer.asUint8List(),
        languages: languages,
      );
      return [
        for (final l in found)
          TextLine(
            l.text,
            Rect.fromLTWH(
              l.box.left * page.width,
              l.box.top * page.height,
              l.box.width * page.width,
              l.box.height * page.height,
            ),
          ),
      ];
    } finally {
      for (final i in images.values) {
        i.dispose();
      }
    }
  }

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _sub?.cancel();
    status.dispose();
  }
}

final textIndexerProvider = Provider<TextIndexer>((ref) {
  final indexer = TextIndexer(ref.watch(repositoryProvider));
  ref.onDispose(indexer.dispose);
  return indexer;
});
