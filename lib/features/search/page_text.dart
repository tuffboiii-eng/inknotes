import 'dart:convert';
import 'dart:ui';

import '../editor/elements/page_element.dart';

/// Eine durchsuchbare Textzeile einer Seite mit ihrer Lage (Seitenkoordinaten).
class TextLine {
  const TextLine(this.text, this.rect, {this.handwriting = true});

  final String text;
  final Rect rect;

  /// true = erkannte Handschrift/PDF-Text, false = getippte Textbox.
  final bool handwriting;
}

/// Inhalt der Spalte `recognizedText`: von der Texterkennung gefundene Zeilen.
///
/// Format: `{"v":1,"l":[["Text",left,top,width,height],…]}`.
String encodeRecognized(List<TextLine> lines) => jsonEncode({
  'v': 1,
  'l': [
    for (final l in lines)
      [
        l.text,
        _r(l.rect.left),
        _r(l.rect.top),
        _r(l.rect.width),
        _r(l.rect.height),
      ],
  ],
});

double _r(double v) => (v * 10).roundToDouble() / 10;

List<TextLine> decodeRecognized(String? json) {
  if (json == null || json.isEmpty) return const [];
  try {
    final m = jsonDecode(json) as Map<String, dynamic>;
    final out = <TextLine>[];
    for (final e in (m['l'] as List? ?? const [])) {
      final a = e as List;
      if (a.length < 5) continue;
      out.add(
        TextLine(
          a[0] as String,
          Rect.fromLTWH(
            (a[1] as num).toDouble(),
            (a[2] as num).toDouble(),
            (a[3] as num).toDouble(),
            (a[4] as num).toDouble(),
          ),
        ),
      );
    }
    return out;
  } catch (_) {
    return const [];
  }
}

/// Alle durchsuchbaren Zeilen einer Seite: getippte Textboxen (immer aktuell)
/// und erkannte Handschrift.
List<TextLine> searchableLines({String? elements, String? recognized}) {
  return [
    for (final e in decodeElements(elements))
      if (e is TextElement && e.text.trim().isNotEmpty)
        TextLine(e.text, e.rect, handwriting: false),
    ...decodeRecognized(recognized),
  ];
}

/// Vereinheitlicht Text für den Vergleich (Groß-/Kleinschreibung, Leerraum).
String normalizeForSearch(String s) =>
    s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Ein Treffer auf einer Seite.
class PageMatch {
  const PageMatch({
    required this.rect,
    required this.snippet,
    required this.handwriting,
  });

  /// Geschätzte Lage des gefundenen Worts (Seitenkoordinaten).
  final Rect rect;

  /// Kurzer Textausschnitt um den Treffer.
  final String snippet;
  final bool handwriting;
}

/// Sucht [query] in den Zeilen einer Seite.
List<PageMatch> findMatches(String query, List<TextLine> lines) {
  final q = normalizeForSearch(query.trim());
  if (q.isEmpty) return const [];
  final out = <PageMatch>[];
  for (final line in lines) {
    final text = line.text.replaceAll(RegExp(r'\s+'), ' ');
    final hay = text.toLowerCase();
    var from = 0;
    while (true) {
      final at = hay.indexOf(q, from);
      if (at < 0) break;
      out.add(
        PageMatch(
          rect: _subRect(line, text, at, q.length),
          snippet: _snippet(text, at, q.length),
          handwriting: line.handwriting,
        ),
      );
      from = at + q.length;
    }
  }
  return out;
}

/// Bei einzeiligen erkannten Zeilen wird der Treffer anteilig eingegrenzt,
/// bei Textboxen (mehrzeilig) die ganze Box markiert.
Rect _subRect(TextLine line, String text, int at, int len) {
  final r = line.rect;
  if (!line.handwriting || text.isEmpty) return r;
  final left = r.left + r.width * at / text.length;
  final width = (r.width * len / text.length).clamp(r.height * 0.6, r.width);
  return Rect.fromLTWH(
    left.clamp(r.left, r.right - width),
    r.top,
    width,
    r.height,
  ).inflate(2);
}

String _snippet(String text, int at, int len) {
  const ctx = 28;
  final start = (at - ctx).clamp(0, text.length);
  final end = (at + len + ctx).clamp(0, text.length);
  return '${start > 0 ? '…' : ''}'
      '${text.substring(start, end).trim()}'
      '${end < text.length ? '…' : ''}';
}
