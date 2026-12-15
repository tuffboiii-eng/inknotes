import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../tool_settings.dart';
import 'stickers.dart';

/// Ein Objekt auf einer Seite neben der Tinte: Textbox, Bild, Form oder
/// Sticker.
///
/// Unveränderlich; Änderungen erzeugen eine Kopie (wichtig für Widerrufen).
/// Koordinaten in Seitenpunkten (wie die Striche). [rotation] in Bogenmaß um
/// die Mitte von [rect].
sealed class PageElement {
  const PageElement({required this.id, required this.rect, this.rotation = 0});

  final String id;
  final Rect rect;
  final double rotation;

  PageElement copyBase({Rect? rect, double? rotation});

  PageElement withRect(Rect rect) => copyBase(rect: rect);

  PageElement translated(Offset d) => copyBase(rect: rect.shift(d));

  /// Skaliert um [anchor] (Lasso: Größe ändern).
  PageElement scaled(Offset anchor, double f) => copyBase(
    rect: Rect.fromLTWH(
      anchor.dx + (rect.left - anchor.dx) * f,
      anchor.dy + (rect.top - anchor.dy) * f,
      rect.width * f,
      rect.height * f,
    ),
  );

  /// Dreht um [center] (Lasso: drehen).
  PageElement rotated(Offset center, double angle) {
    final c = rotatePoint(rect.center, center, angle);
    return copyBase(
      rect: Rect.fromCenter(center: c, width: rect.width, height: rect.height),
      rotation: _normAngle(rotation + angle),
    );
  }

  /// Umrandung inklusive Drehung (achsenparallel).
  Rect get bounds => rotation == 0 ? rect : rotatedBounds(rect, rotation);

  Map<String, Object?> toJson();

  Map<String, Object?> baseJson(String type) => {
    't': type,
    'id': id,
    'r': [rect.left, rect.top, rect.width, rect.height],
    if (rotation != 0) 'rot': rotation,
  };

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
    final rot = (j['rot'] as num?)?.toDouble() ?? 0;
    int i(String k, int d) => (j[k] as num?)?.toInt() ?? d;
    switch (j['t']) {
      case 'text':
        return TextElement(
          id: id,
          rect: rect,
          rotation: rot,
          text: j['text'] as String? ?? '',
          fontSize: (j['size'] as num?)?.toDouble() ?? 18,
          color: i('color', 0xFF000000),
          bold: j['bold'] == true,
          italic: j['italic'] == true,
          underline: j['underline'] == true,
          align: i('align', 0).clamp(0, 2),
          font: TextFont
              .values[i('font', 0).clamp(0, TextFont.values.length - 1)],
          background: i('bg', 0),
        );
      case 'image':
        final c = j['crop'];
        return ImageElement(
          id: id,
          rect: rect,
          rotation: rot,
          assetId: j['asset'] as String? ?? '',
          crop: c is List && c.length == 4
              ? Rect.fromLTRB(
                  (c[0] as num).toDouble(),
                  (c[1] as num).toDouble(),
                  (c[2] as num).toDouble(),
                  (c[3] as num).toDouble(),
                )
              : const Rect.fromLTRB(0, 0, 1, 1),
        );
      case 'shape':
        return ShapeElement(
          id: id,
          rect: rect,
          rotation: rot,
          kind: ShapeTool
              .values[i('kind', 3).clamp(1, ShapeTool.values.length - 1)],
          strokeColor: i('stroke', 0xFF000000),
          strokeWidth: (j['w'] as num?)?.toDouble() ?? 2,
          fill: i('fill', 0),
          flipX: j['fx'] == true,
          flipY: j['fy'] == true,
        );
      case 'sticker':
        return StickerElement(
          id: id,
          rect: rect,
          rotation: rot,
          sticker: j['s'] as String? ?? '',
        );
    }
    return null;
  }
}

double _normAngle(double a) {
  const twoPi = math.pi * 2;
  var r = a % twoPi;
  if (r > math.pi) r -= twoPi;
  if (r.abs() < 1e-6) r = 0;
  return r;
}

Offset rotatePoint(Offset p, Offset center, double angle) {
  if (angle == 0) return p;
  final c = math.cos(angle), s = math.sin(angle);
  final d = p - center;
  return center + Offset(d.dx * c - d.dy * s, d.dx * s + d.dy * c);
}

/// Achsenparallele Umrandung eines gedrehten Rechtecks.
Rect rotatedBounds(Rect r, double angle) {
  final pts = [
    r.topLeft,
    r.topRight,
    r.bottomLeft,
    r.bottomRight,
  ].map((p) => rotatePoint(p, r.center, angle));
  var minX = double.infinity, minY = double.infinity;
  var maxX = -double.infinity, maxY = -double.infinity;
  for (final p in pts) {
    minX = math.min(minX, p.dx);
    minY = math.min(minY, p.dy);
    maxX = math.max(maxX, p.dx);
    maxY = math.max(maxY, p.dy);
  }
  return Rect.fromLTRB(minX, minY, maxX, maxY);
}

class TextElement extends PageElement {
  const TextElement({
    required super.id,
    required super.rect,
    super.rotation,
    required this.text,
    this.fontSize = 18,
    this.color = 0xFF000000,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.align = 0,
    this.font = TextFont.sans,
    this.background = 0,
  });

  final String text;
  final double fontSize;
  final int color;
  final bool bold;
  final bool italic;
  final bool underline;

  /// 0 = links, 1 = mittig, 2 = rechts
  final int align;
  final TextFont font;

  /// Hintergrundfarbe der Box (0 = keine).
  final int background;

  TextAlign get textAlign =>
      const [TextAlign.left, TextAlign.center, TextAlign.right][align];

  TextStyle get style => TextStyle(
    fontSize: fontSize,
    height: 1.3,
    color: Color(color),
    fontFamily: font.family,
    fontFamilyFallback: font.fallback,
    fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    decoration: underline ? TextDecoration.underline : TextDecoration.none,
    decorationColor: Color(color),
  );

  TextElement copyWith({
    Rect? rect,
    double? rotation,
    String? text,
    double? fontSize,
    int? color,
    bool? bold,
    bool? italic,
    bool? underline,
    int? align,
    TextFont? font,
    int? background,
  }) => TextElement(
    id: id,
    rect: rect ?? this.rect,
    rotation: rotation ?? this.rotation,
    text: text ?? this.text,
    fontSize: fontSize ?? this.fontSize,
    color: color ?? this.color,
    bold: bold ?? this.bold,
    italic: italic ?? this.italic,
    underline: underline ?? this.underline,
    align: align ?? this.align,
    font: font ?? this.font,
    background: background ?? this.background,
  );

  @override
  TextElement copyBase({Rect? rect, double? rotation}) =>
      copyWith(rect: rect, rotation: rotation);

  @override
  TextElement scaled(Offset anchor, double f) =>
      (super.scaled(anchor, f) as TextElement).copyWith(
        fontSize: (fontSize * f).clamp(4, 400),
      );

  /// Höhe des Texts bei der Breite der Box.
  double measureHeight() {
    final tp = TextPainter(
      text: TextSpan(text: text.isEmpty ? ' ' : text, style: style),
      textAlign: textAlign,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: rect.width);
    return tp.height;
  }

  @override
  Map<String, Object?> toJson() => {
    ...baseJson('text'),
    'text': text,
    'size': fontSize,
    'color': color,
    'bold': bold,
    if (italic) 'italic': true,
    if (underline) 'underline': true,
    if (align != 0) 'align': align,
    if (font != TextFont.sans) 'font': font.index,
    if (background != 0) 'bg': background,
  };
}

class ImageElement extends PageElement {
  const ImageElement({
    required super.id,
    required super.rect,
    super.rotation,
    required this.assetId,
    this.crop = const Rect.fromLTRB(0, 0, 1, 1),
  });

  final String assetId;

  /// Sichtbarer Ausschnitt des Bilds (0…1).
  final Rect crop;

  ImageElement copyWith({Rect? rect, double? rotation, Rect? crop}) =>
      ImageElement(
        id: id,
        rect: rect ?? this.rect,
        rotation: rotation ?? this.rotation,
        assetId: assetId,
        crop: crop ?? this.crop,
      );

  @override
  ImageElement copyBase({Rect? rect, double? rotation}) =>
      copyWith(rect: rect, rotation: rotation);

  @override
  Map<String, Object?> toJson() => {
    ...baseJson('image'),
    'asset': assetId,
    if (crop != const Rect.fromLTRB(0, 0, 1, 1))
      'crop': [crop.left, crop.top, crop.right, crop.bottom],
  };
}

/// Saubere geometrische Form (Formen-Werkzeug). Linien und Pfeile laufen
/// diagonal durch [rect]; [flipX]/[flipY] bestimmen die Richtung.
class ShapeElement extends PageElement {
  const ShapeElement({
    required super.id,
    required super.rect,
    super.rotation,
    required this.kind,
    this.strokeColor = 0xFF000000,
    this.strokeWidth = 2,
    this.fill = 0,
    this.flipX = false,
    this.flipY = false,
  });

  final ShapeTool kind;
  final int strokeColor;
  final double strokeWidth;

  /// Füllfarbe (0 = ohne).
  final int fill;
  final bool flipX;
  final bool flipY;

  bool get isLine => kind == ShapeTool.line || kind == ShapeTool.arrow;

  /// Start- und Endpunkt (nur Linie/Pfeil).
  (Offset, Offset) get endpoints {
    final a = Offset(
      flipX ? rect.right : rect.left,
      flipY ? rect.bottom : rect.top,
    );
    final b = Offset(
      flipX ? rect.left : rect.right,
      flipY ? rect.top : rect.bottom,
    );
    return (a, b);
  }

  /// Erzeugt eine Linie/einen Pfeil von [a] nach [b].
  static ShapeElement line({
    required String id,
    required ShapeTool kind,
    required Offset a,
    required Offset b,
    required int color,
    required double width,
  }) => ShapeElement(
    id: id,
    rect: Rect.fromPoints(a, b),
    kind: kind,
    strokeColor: color,
    strokeWidth: width,
    flipX: b.dx < a.dx,
    flipY: b.dy < a.dy,
  );

  ShapeElement copyWith({
    Rect? rect,
    double? rotation,
    int? strokeColor,
    double? strokeWidth,
    int? fill,
  }) => ShapeElement(
    id: id,
    rect: rect ?? this.rect,
    rotation: rotation ?? this.rotation,
    kind: kind,
    strokeColor: strokeColor ?? this.strokeColor,
    strokeWidth: strokeWidth ?? this.strokeWidth,
    fill: fill ?? this.fill,
    flipX: flipX,
    flipY: flipY,
  );

  @override
  ShapeElement copyBase({Rect? rect, double? rotation}) =>
      copyWith(rect: rect, rotation: rotation);

  @override
  ShapeElement scaled(Offset anchor, double f) =>
      (super.scaled(anchor, f) as ShapeElement).copyWith(
        strokeWidth: (strokeWidth * f).clamp(0.3, 80),
      );

  @override
  Rect get bounds => super.bounds.inflate(strokeWidth / 2 + 1);

  /// Umriss der Form (ohne Drehung).
  Path outline() {
    final r = rect;
    switch (kind) {
      case ShapeTool.line:
      case ShapeTool.arrow:
      case ShapeTool.auto:
        final (a, b) = endpoints;
        return Path()
          ..moveTo(a.dx, a.dy)
          ..lineTo(b.dx, b.dy);
      case ShapeTool.rectangle:
        return Path()..addRect(r);
      case ShapeTool.roundedRect:
        final rad = math.min(r.shortestSide * 0.22, 28.0);
        return Path()
          ..addRRect(RRect.fromRectAndRadius(r, Radius.circular(rad)));
      case ShapeTool.ellipse:
        return Path()..addOval(r);
      case ShapeTool.triangle:
        return Path()
          ..moveTo(r.center.dx, r.top)
          ..lineTo(r.right, r.bottom)
          ..lineTo(r.left, r.bottom)
          ..close();
      case ShapeTool.polygon:
        final path = Path();
        for (var i = 0; i < 5; i++) {
          final a = -math.pi / 2 + i * 2 * math.pi / 5;
          final p = Offset(
            r.center.dx + r.width / 2 * math.cos(a),
            r.center.dy + r.height / 2 * math.sin(a),
          );
          i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
        }
        return path..close();
    }
  }

  @override
  Map<String, Object?> toJson() => {
    ...baseJson('shape'),
    'kind': kind.index,
    'stroke': strokeColor,
    'w': strokeWidth,
    if (fill != 0) 'fill': fill,
    if (flipX) 'fx': true,
    if (flipY) 'fy': true,
  };
}

/// Eingebauter Sticker (Vektorgrafik, siehe stickers.dart).
class StickerElement extends PageElement {
  const StickerElement({
    required super.id,
    required super.rect,
    super.rotation,
    required this.sticker,
  });

  final String sticker;

  @override
  StickerElement copyBase({Rect? rect, double? rotation}) => StickerElement(
    id: id,
    rect: rect ?? this.rect,
    rotation: rotation ?? this.rotation,
    sticker: sticker,
  );

  @override
  Map<String, Object?> toJson() => {...baseJson('sticker'), 's': sticker};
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
  final rotated = e.rotation != 0;
  if (rotated) {
    canvas.save();
    final c = e.rect.center;
    canvas.translate(c.dx, c.dy);
    canvas.rotate(e.rotation);
    canvas.translate(-c.dx, -c.dy);
  }
  switch (e) {
    case TextElement():
      if (e.background != 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(e.rect.inflate(4), const Radius.circular(4)),
          Paint()..color = Color(e.background),
        );
      }
      if (e.text.isNotEmpty) {
        final tp = TextPainter(
          text: TextSpan(text: e.text, style: e.style),
          textAlign: e.textAlign,
          textDirection: TextDirection.ltr,
        )..layout(minWidth: e.rect.width, maxWidth: e.rect.width);
        tp.paint(canvas, e.rect.topLeft);
      }
    case ImageElement():
      final img = imageFor(e.assetId);
      if (img == null) {
        canvas.drawRect(e.rect, Paint()..color = const Color(0x14000000));
      } else {
        final w = img.width.toDouble(), h = img.height.toDouble();
        final src = Rect.fromLTRB(
          e.crop.left * w,
          e.crop.top * h,
          e.crop.right * w,
          e.crop.bottom * h,
        );
        canvas.drawImageRect(
          img,
          src,
          e.rect,
          Paint()
            ..filterQuality = FilterQuality.medium
            ..isAntiAlias = true,
        );
      }
    case ShapeElement():
      final path = e.outline();
      if (e.fill != 0 && !e.isLine) {
        canvas.drawPath(path, Paint()..color = Color(e.fill));
      }
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = e.strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Color(e.strokeColor)
        ..isAntiAlias = true;
      canvas.drawPath(path, stroke);
      if (e.kind == ShapeTool.arrow) {
        final (a, b) = e.endpoints;
        final dir = b - a;
        if (dir.distance > 0.5) {
          final ang = math.atan2(dir.dy, dir.dx);
          final len = math.max(10.0, e.strokeWidth * 4.5);
          Offset tip(double da) =>
              b - Offset(math.cos(ang + da), math.sin(ang + da)) * len;
          canvas.drawPath(
            Path()
              ..moveTo(tip(0.45).dx, tip(0.45).dy)
              ..lineTo(b.dx, b.dy)
              ..lineTo(tip(-0.45).dx, tip(-0.45).dy),
            stroke,
          );
        }
      }
    case StickerElement():
      paintSticker(canvas, e.sticker, e.rect);
  }
  if (rotated) canvas.restore();
}
