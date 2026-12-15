import 'dart:math' as math;
import 'dart:ui';

/// Erkannte Form.
enum ShapeKind { line, triangle, rectangle, polygon, ellipse }

class RecognizedShape {
  const RecognizedShape(this.kind, this.points);
  final ShapeKind kind;

  /// Idealer Umriss als dicht abgetastete Punktfolge (bei geschlossenen
  /// Formen ist der letzte Punkt gleich dem ersten).
  final List<Offset> points;
}

/// Erkennt aus einem frei gezeichneten Strich eine Linie, ein Dreieck,
/// Rechteck, Vieleck oder eine Ellipse. Liefert null, wenn nichts passt –
/// dann bleibt der Strich, wie er ist.
RecognizedShape? recognizeShape(List<Offset> raw) {
  if (raw.length < 3) return null;
  final pts = _resample(raw, 96);
  final bounds = _bounds(pts);
  final diag = math.sqrt(
    bounds.width * bounds.width + bounds.height * bounds.height,
  );
  if (diag < 8) return null;
  final length = _length(pts);
  final ends = (pts.first - pts.last).distance;

  // ---- Linie: fast gerade, Enden weit auseinander
  if (ends > length * 0.8) {
    final dev = _maxDeviation(pts, pts.first, pts.last);
    if (dev < math.max(4, ends * 0.08)) {
      var a = pts.first, b = pts.last;
      // Fast waagerecht/senkrecht → einrasten.
      final angle = math.atan2(b.dy - a.dy, b.dx - a.dx);
      final snapped = (angle / (math.pi / 4)).round() * (math.pi / 4);
      if ((angle - snapped).abs() < 0.09) {
        final len = (b - a).distance;
        b = a + Offset(math.cos(snapped), math.sin(snapped)) * len;
      }
      return RecognizedShape(ShapeKind.line, _densify([a, b], closed: false));
    }
    return null;
  }

  // ---- Geschlossene Formen
  if (ends > math.max(diag * 0.3, length * 0.2)) return null;
  final closed = [...pts, pts.first];

  // Ecken über Douglas-Peucker auf der geschlossenen Kurve
  final simplified = _closedSimplify(closed, diag * 0.085);
  final corners = _mergeClose(simplified, diag * 0.12);

  final ellipseError = _ellipseError(pts, bounds);
  if (corners.length >= 3 && corners.length <= 5) {
    final polyError = _polygonError(pts, corners);
    if (polyError < 0.06 && polyError < ellipseError * 0.9) {
      if (corners.length == 3) {
        return RecognizedShape(
          ShapeKind.triangle,
          _densify(corners, closed: true),
        );
      }
      if (corners.length == 4) {
        final rect = _axisRect(corners, bounds);
        return RecognizedShape(
          ShapeKind.rectangle,
          _densify(rect ?? corners, closed: true),
        );
      }
      return RecognizedShape(
        ShapeKind.polygon,
        _densify(corners, closed: true),
      );
    }
  }
  if (ellipseError < 0.11) {
    return RecognizedShape(ShapeKind.ellipse, _ellipse(bounds));
  }
  return null;
}

// --------------------------------------------------------------------- Helfer

double _length(List<Offset> pts) {
  var l = 0.0;
  for (var i = 1; i < pts.length; i++) {
    l += (pts[i] - pts[i - 1]).distance;
  }
  return l;
}

Rect _bounds(List<Offset> pts) {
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

/// Gleichmäßig verteilte Punkte entlang des Strichs.
List<Offset> _resample(List<Offset> pts, int n) {
  final total = _length(pts);
  if (total == 0) return [pts.first];
  final step = total / (n - 1);
  final out = <Offset>[pts.first];
  var acc = 0.0;
  var prev = pts.first;
  for (var i = 1; i < pts.length; i++) {
    var cur = pts[i];
    var d = (cur - prev).distance;
    while (acc + d >= step && d > 0) {
      final t = (step - acc) / d;
      final q = Offset.lerp(prev, cur, t)!;
      out.add(q);
      prev = q;
      d = (cur - prev).distance;
      acc = 0;
    }
    acc += d;
    prev = cur;
  }
  if (out.length < n) out.add(pts.last);
  return out;
}

double _distToSegment(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final len2 = ab.dx * ab.dx + ab.dy * ab.dy;
  if (len2 == 0) return (p - a).distance;
  final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / len2).clamp(0.0, 1.0);
  return (p - (a + ab * t)).distance;
}

double _maxDeviation(List<Offset> pts, Offset a, Offset b) {
  var m = 0.0;
  for (final p in pts) {
    m = math.max(m, _distToSegment(p, a, b));
  }
  return m;
}

List<Offset> _douglasPeucker(List<Offset> pts, double eps) {
  if (pts.length < 3) return pts;
  var maxD = 0.0;
  var idx = 0;
  for (var i = 1; i < pts.length - 1; i++) {
    final d = _distToSegment(pts[i], pts.first, pts.last);
    if (d > maxD) {
      maxD = d;
      idx = i;
    }
  }
  if (maxD <= eps) return [pts.first, pts.last];
  final left = _douglasPeucker(pts.sublist(0, idx + 1), eps);
  final right = _douglasPeucker(pts.sublist(idx), eps);
  return [...left.sublist(0, left.length - 1), ...right];
}

/// Vereinfachung einer geschlossenen Kurve: Start beim Punkt, der am
/// weitesten vom Anfang entfernt ist, damit keine Ecke verloren geht.
List<Offset> _closedSimplify(List<Offset> closed, double eps) {
  final open = closed.sublist(0, closed.length - 1);
  var far = 0;
  var farD = 0.0;
  for (var i = 0; i < open.length; i++) {
    final d = (open[i] - open.first).distance;
    if (d > farD) {
      farD = d;
      far = i;
    }
  }
  final a = _douglasPeucker(open.sublist(0, far + 1), eps);
  final b = _douglasPeucker([...open.sublist(far), open.first], eps);
  final pts = [...a.sublist(0, a.length - 1), ...b.sublist(0, b.length - 1)];
  // Startpunkt ist nur dann eine Ecke, wenn dort ein Knick ist.
  if (pts.length > 3) {
    final prev = pts.last, cur = pts.first, next = pts[1];
    if (_distToSegment(cur, prev, next) < eps) pts.removeAt(0);
  }
  return pts;
}

List<Offset> _mergeClose(List<Offset> pts, double minDist) {
  final out = <Offset>[];
  for (final p in pts) {
    if (out.isEmpty || (p - out.last).distance > minDist) out.add(p);
  }
  while (out.length > 2 && (out.first - out.last).distance <= minDist) {
    out.removeLast();
  }
  return out;
}

/// Mittlerer Abstand zur Vieleckkante, relativ zur Diagonale.
double _polygonError(List<Offset> pts, List<Offset> poly) {
  final b = _bounds(pts);
  final diag = math.max(1.0, (b.bottomRight - b.topLeft).distance);
  var sum = 0.0;
  for (final p in pts) {
    var m = double.infinity;
    for (var i = 0; i < poly.length; i++) {
      m = math.min(m, _distToSegment(p, poly[i], poly[(i + 1) % poly.length]));
    }
    sum += m;
  }
  return sum / pts.length / diag;
}

/// Abweichung von der Ellipse im Begrenzungsrechteck (0 = perfekt).
double _ellipseError(List<Offset> pts, Rect b) {
  final rx = b.width / 2, ry = b.height / 2;
  if (rx < 2 || ry < 2) return double.infinity;
  final c = b.center;
  var sum = 0.0;
  for (final p in pts) {
    final dx = (p.dx - c.dx) / rx, dy = (p.dy - c.dy) / ry;
    sum += (math.sqrt(dx * dx + dy * dy) - 1).abs();
  }
  return sum / pts.length;
}

/// Viereck mit fast achsparallelen Kanten → exaktes Rechteck.
List<Offset>? _axisRect(List<Offset> c, Rect bounds) {
  for (var i = 0; i < 4; i++) {
    final d = c[(i + 1) % 4] - c[i];
    final a = math.atan2(d.dy, d.dx).abs() % (math.pi / 2);
    final off = math.min(a, math.pi / 2 - a);
    if (off > 0.26) return null; // ~15°
  }
  return [
    bounds.topLeft,
    bounds.topRight,
    bounds.bottomRight,
    bounds.bottomLeft,
  ];
}

List<Offset> _densify(List<Offset> corners, {required bool closed}) {
  final pts = closed ? [...corners, corners.first] : corners;
  final out = <Offset>[];
  for (var i = 0; i < pts.length - 1; i++) {
    final a = pts[i], b = pts[i + 1];
    final n = math.max(2, ((b - a).distance / 3).ceil());
    for (var j = 0; j < n; j++) {
      out.add(Offset.lerp(a, b, j / n)!);
    }
  }
  out.add(pts.last);
  return out;
}

List<Offset> _ellipse(Rect b) {
  final c = b.center;
  final rx = b.width / 2, ry = b.height / 2;
  final n = math.max(48, (math.pi * (rx + ry) / 3).ceil());
  return [
    for (var i = 0; i <= n; i++)
      Offset(
        c.dx + rx * math.cos(-math.pi / 2 + 2 * math.pi * i / n),
        c.dy + ry * math.sin(-math.pi / 2 + 2 * math.pi * i / n),
      ),
  ];
}
