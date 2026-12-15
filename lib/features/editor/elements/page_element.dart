import 'dart:convert';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Ein Objekt auf einer Seite neben der Tinte: Textbox oder Bild.
///
/// Unveränderlich; Änderungen erzeugen eine Kopie (wichtig für Widerrufen).
/// Koordinaten in Seitenpunkten (wie die Striche).
sealed class PageElement {
  const PageElement({required this.id, required this.rect});

  final String id;
  final Rect rect;

  PageElement withRect(Rect rect);

  PageElement translated(Offset d) => withRect(rect.shift(d));

  /// Skaliert um [anchor] (Lasso: Größe ändern).
  PageElement scaled(Offset anchor, double f);

  Map<String, Object?> toJson();

  static PageElement? fromJson(Map<String, dynamic> j) {
    final r = j['r'];
    if (r is! List || r.length != 4) return null;
    final rect = Rect.fromLTWH(
      (r[0] as num).toDouble(),
      (r[1] as num).toDouble(),
      (r[2] as num).toDouble(),
      (r[3] as num).toDouble(),
    );
    final id = j['id'] as String? ?? '';
    switch (j['t']) {
      case 'text':
        return TextElement(
          id: id,
          rect: rect,
          text: j['text'] as String? ?? '',
          fontSize: (j['size'] as num?)?.toDouble() ?? 18,
          color: (j['color'] as num?)?.toInt() ?? 0xFF000000,
          bold: j['bold'] == true,
        );
      case 'image':
        return ImageElement(
          id: id,
          rect: rect,
          assetId: j['asset'] as String? ?? '',
        );
    }
    return null;
  }
}

List<double> _rectJson(Rect r) => [r.left, r.top, r.width, r.height];

class TextElement extends PageElement {
  const TextElement({
    required super.id,
    required super.rect,
    required this.text,
    this.fontSize = 18,
    this.color = 0xFF000000,
    this.bold = false,
  });

  final String text;
  final double fontSize;
  final int color;
  final bool bold;

  TextStyle get style => TextStyle(
    fontSize: fontSize,
    height: 1.3,
    color: Color(color),
    fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
  );

  TextElement copyWith({
    Rect? rect,
    String? text,
    double? fontSize,
    int? color,
    bool? bold,
  }) => TextElement(
    id: id,
    rect: rect ?? this.rect,
    text: text ?? this.text,
    fontSize: fontSize ?? this.fontSize,
    color: color ?? this.color,
    bold: bold ?? this.bold,
  );

  @override
  TextElement withRect(Rect rect) => copyWith(rect: rect);

  @override
  TextElement scaled(Offset anchor, double f) => copyWith(
    rect: Rect.fromLTWH(
      anchor.dx + (rect.left - anchor.dx) * f,
      anchor.dy + (rect.top - anchor.dy) * f,
      rect.width * f,
      rect.height * f,
    ),
    fontSize: (fontSize * f).clamp(4, 400),
  );

  /// Höhe des Texts bei der Breite der Box.
  double measureHeight() {
    final tp = TextPainter(
      text: TextSpan(text: text.isEmpty ? ' ' : text, style: style),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: rect.width);
    return tp.height;
  }

  @override
  Map<String, Object?> toJson() => {
    't': 'text',
    'id': id,
    'r': _rectJson(rect),
    'text': text,
    'size': fontSize,
    'color': color,
    'bold': bold,
  };
}

class ImageElement extends PageElement {
  const ImageElement({
    required super.id,
    required super.rect,
    required this.assetId,
  });

  final String assetId;

  @override
  ImageElement withRect(Rect rect) =>
      ImageElement(id: id, rect: rect, assetId: assetId);

  @override
  ImageElement scaled(Offset anchor, double f) => withRect(
    Rect.fromLTWH(
      anchor.dx + (rect.left - anchor.dx) * f,
      anchor.dy + (rect.top - anchor.dy) * f,
      rect.width * f,
      rect.height * f,
    ),
  );

  @override
  Map<String, Object?> toJson() => {
    't': 'image',
    'id': id,
    'r': _rectJson(rect),
    'asset': assetId,
  };
}

String? encodeElements(List<PageElement> elements) => elements.isEmpty
    ? null
    : jsonEncode([for (final e in elements) e.toJson()]);

List<PageElement> decodeElements(String? json) {
  if (json == null || json.isEmpty) return [];
  try {
    final list = jsonDecode(json);
    if (list is! List) return [];
    return [
      for (final j in list)
        if (j is Map<String, dynamic>) ?PageElement.fromJson(j),
    ];
  } on FormatException {
    return [];
  }
}

/// Zeichnet Elemente (unter der Tinte). Bilder, die noch nicht geladen sind,
/// erscheinen als hellgrauer Platzhalter.
void paintElements(
  Canvas canvas,
  Iterable<PageElement> elements,
  ui.Image? Function(String assetId) imageFor, {
  Set<String> hidden = const {},
}) {
  for (final e in elements) {
    if (hidden.contains(e.id)) continue;
    paintElement(canvas, e, imageFor);
  }
}

void paintElement(
  Canvas canvas,
  PageElement e,
  ui.Image? Function(String assetId) imageFor,
) {
  switch (e) {
    case TextElement():
      if (e.text.isEmpty) return;
      final tp = TextPainter(
        text: TextSpan(text: e.text, style: e.style),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: e.rect.width);
      tp.paint(canvas, e.rect.topLeft);
    case ImageElement():
      final img = imageFor(e.assetId);
      if (img == null) {
        canvas.drawRect(e.rect, Paint()..color = const Color(0x14000000));
        return;
      }
      canvas.drawImageRect(
        img,
        Offset.zero & Size(img.width.toDouble(), img.height.toDouble()),
        e.rect,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..isAntiAlias = true,
      );
  }
}
