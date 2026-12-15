import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'stroke_renderer.dart';

/// Werkzeug, mit dem ein Strich gezeichnet wurde.
/// Index wird gespeichert – nur am Ende erweitern.
enum InkTool { pen, highlighter, shape }

/// Stiftarten. Index wird gespeichert – nur am Ende erweitern.
enum PenType { fountain, ballpoint, pencil, brush }

/// Ein Eingabepunkt in Seitenkoordinaten (PDF-Punkte).
class InkPoint {
  const InkPoint(this.x, this.y, this.pressure);
  final double x;
  final double y;

  /// 0…1; bei Eingaben ohne Druck (Maus/Finger) 0.5.
  final double pressure;

  Offset get offset => Offset(x, y);
}

/// Ein unveränderlicher Strich. Pfad und Begrenzung werden einmal berechnet
/// und dann zwischengespeichert – so bleibt das Neuzeichnen billig.
class Stroke {
  Stroke({
    required this.tool,
    required this.penType,
    required this.color,
    required this.width,
    required this.points,
    required this.hasPressure,
  });

  final InkTool tool;
  final PenType penType;
  final int color;
  final double width;
  final List<InkPoint> points;
  final bool hasPressure;

  Path? _path;
  Rect? _bounds;

  Path get path => _path ??= buildStrokePath(this, complete: true);

  /// Begrenzung inklusive Strichbreite.
  Rect get bounds {
    if (_bounds != null) return _bounds!;
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    for (final p in points) {
      if (p.x < minX) minX = p.x;
      if (p.y < minY) minY = p.y;
      if (p.x > maxX) maxX = p.x;
      if (p.y > maxY) maxY = p.y;
    }
    final pad = width * 1.5 + 2;
    return _bounds = Rect.fromLTRB(
      minX - pad,
      minY - pad,
      maxX + pad,
      maxY + pad,
    );
  }

  Stroke withPoints(List<InkPoint> pts) => Stroke(
    tool: tool,
    penType: penType,
    color: color,
    width: width,
    points: pts,
    hasPressure: hasPressure,
  );

  Stroke translated(Offset d) => withPoints([
    for (final p in points) InkPoint(p.x + d.dx, p.y + d.dy, p.pressure),
  ]);

  /// Skaliert Punkte und Strichbreite um [anchor].
  Stroke scaled(Offset anchor, double f) => Stroke(
    tool: tool,
    penType: penType,
    color: color,
    width: width * f,
    hasPressure: hasPressure,
    points: [
      for (final p in points)
        InkPoint(
          anchor.dx + (p.x - anchor.dx) * f,
          anchor.dy + (p.y - anchor.dy) * f,
          p.pressure,
        ),
    ],
  );

  /// Dreht die Punkte um [center].
  Stroke rotated(Offset center, double angle) {
    if (angle == 0) return this;
    final c = math.cos(angle), sn = math.sin(angle);
    return withPoints([
      for (final p in points)
        InkPoint(
          center.dx + (p.x - center.dx) * c - (p.y - center.dy) * sn,
          center.dy + (p.x - center.dx) * sn + (p.y - center.dy) * c,
          p.pressure,
        ),
    ]);
  }

  Stroke withColor(int c) => Stroke(
    tool: tool,
    penType: penType,
    color: c,
    width: width,
    points: points,
    hasPressure: hasPressure,
  );
}

// ------------------------------------------------------------ Speicherformat
//
// Kompaktes Binärformat (Little Endian):
//   'INK1'  u32 Anzahl
//   je Strich: u8 tool, u8 penType, u8 flags(bit0 = Druck), u8 reserviert,
//              u32 Farbe, f32 Breite, u32 Punktanzahl, n × (f32 x, f32 y, f32 p)

const _magic = 0x314B4E49; // "INK1"

Uint8List encodeStrokes(List<Stroke> strokes) {
  var size = 8;
  for (final s in strokes) {
    size += 16 + s.points.length * 12;
  }
  final data = ByteData(size);
  var o = 0;
  data.setUint32(o, _magic, Endian.little);
  data.setUint32(o + 4, strokes.length, Endian.little);
  o += 8;
  for (final s in strokes) {
    data.setUint8(o, s.tool.index);
    data.setUint8(o + 1, s.penType.index);
    data.setUint8(o + 2, s.hasPressure ? 1 : 0);
    data.setUint8(o + 3, 0);
    data.setUint32(o + 4, s.color, Endian.little);
    data.setFloat32(o + 8, s.width, Endian.little);
    data.setUint32(o + 12, s.points.length, Endian.little);
    o += 16;
    for (final p in s.points) {
      data.setFloat32(o, p.x, Endian.little);
      data.setFloat32(o + 4, p.y, Endian.little);
      data.setFloat32(o + 8, p.pressure, Endian.little);
      o += 12;
    }
  }
  return data.buffer.asUint8List();
}

List<Stroke> decodeStrokes(Uint8List? bytes) {
  if (bytes == null || bytes.length < 8) return [];
  final data = ByteData.sublistView(bytes);
  if (data.getUint32(0, Endian.little) != _magic) return [];
  final count = data.getUint32(4, Endian.little);
  final result = <Stroke>[];
  var o = 8;
  for (var i = 0; i < count && o + 16 <= bytes.length; i++) {
    final tool = data.getUint8(o);
    final pen = data.getUint8(o + 1);
    final flags = data.getUint8(o + 2);
    final color = data.getUint32(o + 4, Endian.little);
    final width = data.getFloat32(o + 8, Endian.little);
    final n = data.getUint32(o + 12, Endian.little);
    o += 16;
    if (o + n * 12 > bytes.length) break;
    final pts = List<InkPoint>.generate(n, (j) {
      final b = o + j * 12;
      return InkPoint(
        data.getFloat32(b, Endian.little),
        data.getFloat32(b + 4, Endian.little),
        data.getFloat32(b + 8, Endian.little),
      );
    });
    o += n * 12;
    result.add(
      Stroke(
        tool: InkTool.values[tool.clamp(0, InkTool.values.length - 1)],
        penType: PenType.values[pen.clamp(0, PenType.values.length - 1)],
        color: color,
        width: width,
        points: pts,
        hasPressure: flags & 1 == 1,
      ),
    );
  }
  return result;
}
