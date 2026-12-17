import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

/// Vier Ecken eines Dokuments in der Reihenfolge
/// oben links, oben rechts, unten rechts, unten links.
class Quad {
  Quad(List<Offset> points) : points = List.unmodifiable(points) {
    assert(points.length == 4);
  }

  /// Ordnet vier beliebige Punkte im Uhrzeigersinn, beginnend oben links.
  factory Quad.ordered(List<Offset> pts) {
    final c = pts.fold(Offset.zero, (a, b) => a + b) / 4;
    final sorted = [...pts]
      ..sort(
        (a, b) => math
            .atan2(a.dy - c.dy, a.dx - c.dx)
            .compareTo(math.atan2(b.dy - c.dy, b.dx - c.dx)),
      );
    // atan2 aufsteigend = im Uhrzeigersinn (y nach unten).
    var start = 0;
    var best = double.infinity;
    for (var i = 0; i < 4; i++) {
      final s = sorted[i].dx + sorted[i].dy;
      if (s < best) {
        best = s;
        start = i;
      }
    }
    return Quad([for (var i = 0; i < 4; i++) sorted[(start + i) % 4]]);
  }

  factory Quad.fromRect(double l, double t, double r, double b) =>
      Quad([Offset(l, t), Offset(r, t), Offset(r, b), Offset(l, b)]);

  final List<Offset> points;

  Offset get tl => points[0];
  Offset get tr => points[1];
  Offset get br => points[2];
  Offset get bl => points[3];

  Quad scale(double sx, [double? sy]) =>
      Quad([for (final p in points) Offset(p.dx * sx, p.dy * (sy ?? sx))]);

  Quad map(Offset Function(Offset) f) => Quad([for (final p in points) f(p)]);

  Quad withPoint(int i, Offset p) =>
      Quad([for (var k = 0; k < 4; k++) k == i ? p : points[k]]);

  double get area => polygonArea(points).abs();

  Offset get center => points.fold(Offset.zero, (a, b) => a + b) / 4;

  double get diagonal => math.max((tl - br).distance, (tr - bl).distance);

  bool get isConvex {
    double? sign;
    for (var i = 0; i < 4; i++) {
      final a = points[i], b = points[(i + 1) % 4], c = points[(i + 2) % 4];
      final cr = cross(b - a, c - b);
      if (cr.abs() < 1e-9) return false;
      if (sign == null) {
        sign = cr.sign;
      } else if (cr.sign != sign) {
        return false;
      }
    }
    return true;
  }

  /// Kleinster und größter Innenwinkel in Grad.
  (double, double) get angleRange {
    var lo = 180.0, hi = 0.0;
    for (var i = 0; i < 4; i++) {
      final p = points[i];
      final a = points[(i + 3) % 4] - p, b = points[(i + 1) % 4] - p;
      final cos = (a.dx * b.dx + a.dy * b.dy) / (a.distance * b.distance);
      final deg = math.acos(cos.clamp(-1.0, 1.0)) * 180 / math.pi;
      lo = math.min(lo, deg);
      hi = math.max(hi, deg);
    }
    return (lo, hi);
  }

  /// Größte Verschiebung einer Ecke gegenüber [other].
  double maxCornerDistance(Quad other) {
    var m = 0.0;
    for (var i = 0; i < 4; i++) {
      m = math.max(m, (points[i] - other.points[i]).distance);
    }
    return m;
  }

  static Quad lerp(Quad a, Quad b, double t) => Quad([
    for (var i = 0; i < 4; i++) Offset.lerp(a.points[i], b.points[i], t)!,
  ]);

  /// Größe des entzerrten Dokuments: längste Kanten, gängige Papierformate
  /// (A4, Letter) werden bei kleiner Abweichung genau getroffen.
  Size outputSize({double maxLongSide = 3200, Offset? center}) {
    var w = math.max((tr - tl).distance, (br - bl).distance);
    var h = math.max((bl - tl).distance, (br - tr).distance);
    if (w < 1 || h < 1) return const Size(1, 1);
    var ratio = (center == null ? null : perspectiveRatio(center)) ?? h / w;
    for (final r in const [
      1.41421, // A-Formate hoch
      1.29412, // Letter hoch
      1.64706, // Legal hoch
      1 / 1.41421,
      1 / 1.29412,
      1 / 1.64706,
    ]) {
      if ((ratio / r - 1).abs() < 0.06) {
        ratio = r;
        break;
      }
    }
    final long = math.min(math.max(w, h), maxLongSide);
    if (ratio >= 1) {
      h = long;
      w = long / ratio;
    } else {
      w = long;
      h = long * ratio;
    }
    return Size(w.roundToDouble(), h.roundToDouble());
  }

  /// Echtes Seitenverhältnis (Höhe/Breite) des abgebildeten Rechtecks,
  /// geschätzt über eine Lochkamera mit Bildmitte [center] als Hauptpunkt
  /// (Zhang & He, „Whiteboard scanning“). Bei schräg fotografierten
  /// Blättern sind die sichtbaren Kantenlängen stark verkürzt – das
  /// Verhältnis daraus wäre falsch. Null, wenn nicht schätzbar.
  double? perspectiveRatio(Offset center) {
    List<double> h(Offset p) => [p.dx - center.dx, p.dy - center.dy, 1];
    final m1 = h(tl), m2 = h(tr), m3 = h(bl), m4 = h(br);
    List<double> x(List<double> a, List<double> b) => [
      a[1] * b[2] - a[2] * b[1],
      a[2] * b[0] - a[0] * b[2],
      a[0] * b[1] - a[1] * b[0],
    ];
    double dot(List<double> a, List<double> b) =>
        a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
    final c14 = x(m1, m4);
    final d2 = dot(x(m2, m4), m3), d3 = dot(x(m3, m4), m2);
    if (d2.abs() < 1e-9 || d3.abs() < 1e-9) return null;
    final k2 = dot(c14, m3) / d2, k3 = dot(c14, m2) / d3;
    final n2 = [for (var i = 0; i < 3; i++) k2 * m2[i] - m1[i]];
    final n3 = [for (var i = 0; i < 3; i++) k3 * m3[i] - m1[i]];
    final diag = math.sqrt(center.dx * center.dx + center.dy * center.dy) * 2;
    // Typische Handykamera (~70° Bilddiagonale): f ≈ 0,75 × Diagonale.
    var f2 = 0.5625 * diag * diag;
    // Nur wenn beide Fluchtpunkte endlich sind, lässt sich f bestimmen.
    if ((n2[2] * diag).abs() > 0.03 && (n3[2] * diag).abs() > 0.03) {
      final v = -(n2[0] * n3[0] + n2[1] * n3[1]) / (n2[2] * n3[2]);
      if (v.isFinite && v > 0.09 * diag * diag && v < 16 * diag * diag) {
        f2 = v;
      }
    }
    final a = n2[0] * n2[0] + n2[1] * n2[1] + f2 * n2[2] * n2[2];
    final b = n3[0] * n3[0] + n3[1] * n3[1] + f2 * n3[2] * n3[2];
    if (a <= 0 || b <= 0) return null;
    final r = math.sqrt(b / a);
    return r.isFinite && r > 0.2 && r < 5 ? r : null;
  }

  @override
  String toString() =>
      'Quad(${points.map((p) => '(${p.dx.toStringAsFixed(1)}, ${p.dy.toStringAsFixed(1)})').join(', ')})';
}

double cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;

double polygonArea(List<Offset> pts) {
  var s = 0.0;
  for (var i = 0; i < pts.length; i++) {
    s += cross(pts[i], pts[(i + 1) % pts.length]);
  }
  return s / 2;
}

/// Konvexe Hülle (monotone Kette), gegen den Uhrzeigersinn in Bildkoordinaten
/// mathematisch – Reihenfolge spielt für die Flächenberechnung keine Rolle.
List<Offset> convexHull(List<Offset> pts) {
  if (pts.length < 3) return [...pts];
  final p = [
    ...pts,
  ]..sort((a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy));
  final lower = <Offset>[];
  for (final q in p) {
    while (lower.length >= 2 &&
        cross(
              lower[lower.length - 1] - lower[lower.length - 2],
              q - lower[lower.length - 1],
            ) <=
            0) {
      lower.removeLast();
    }
    lower.add(q);
  }
  final upper = <Offset>[];
  for (final q in p.reversed) {
    while (upper.length >= 2 &&
        cross(
              upper[upper.length - 1] - upper[upper.length - 2],
              q - upper[upper.length - 1],
            ) <=
            0) {
      upper.removeLast();
    }
    upper.add(q);
  }
  lower.removeLast();
  upper.removeLast();
  return [...lower, ...upper];
}

/// Vereinfacht ein geschlossenes Polygon (Ramer–Douglas–Peucker).
List<Offset> simplifyClosed(List<Offset> pts, double eps) {
  if (pts.length <= 4) return pts;
  // Am weitesten entfernten Punkt vom ersten als zweiten Anker nehmen.
  var far = 0;
  var fd = -1.0;
  for (var i = 1; i < pts.length; i++) {
    final d = (pts[i] - pts[0]).distanceSquared;
    if (d > fd) {
      fd = d;
      far = i;
    }
  }
  final a = _rdp(pts.sublist(0, far + 1), eps);
  final b = _rdp([...pts.sublist(far), pts[0]], eps);
  return [...a.sublist(0, a.length - 1), ...b.sublist(0, b.length - 1)];
}

List<Offset> _rdp(List<Offset> pts, double eps) {
  if (pts.length < 3) return pts;
  final a = pts.first, b = pts.last;
  final ab = b - a;
  final len = ab.distance;
  var idx = -1;
  var maxD = 0.0;
  for (var i = 1; i < pts.length - 1; i++) {
    final d = len < 1e-9
        ? (pts[i] - a).distance
        : cross(ab, pts[i] - a).abs() / len;
    if (d > maxD) {
      maxD = d;
      idx = i;
    }
  }
  if (maxD <= eps) return [a, b];
  final l = _rdp(pts.sublist(0, idx + 1), eps);
  final r = _rdp(pts.sublist(idx), eps);
  return [...l.sublist(0, l.length - 1), ...r];
}

/// Viereck größter Fläche mit Ecken auf der konvexen Hülle [hull].
Quad? maxAreaQuad(List<Offset> hull) {
  var h = hull;
  if (h.length < 4) return null;
  var eps = 0.5;
  while (h.length > 40) {
    h = simplifyClosed(hull, eps);
    eps *= 1.6;
  }
  if (h.length < 4) return null;
  final n = h.length;
  double tri(Offset a, Offset b, Offset c) => cross(b - a, c - a).abs();
  var best = -1.0;
  List<Offset>? quad;
  for (var i = 0; i < n; i++) {
    for (var j = i + 2; j < n; j++) {
      if (i == 0 && j == n - 1) continue;
      var bestB = -1.0;
      var bi = -1;
      for (var k = i + 1; k < j; k++) {
        final a = tri(h[i], h[k], h[j]);
        if (a > bestB) {
          bestB = a;
          bi = k;
        }
      }
      var bestD = -1.0;
      var di = -1;
      for (var k = j + 1; k < i + n; k++) {
        final kk = k % n;
        final a = tri(h[i], h[kk], h[j]);
        if (a > bestD) {
          bestD = a;
          di = kk;
        }
      }
      if (bi < 0 || di < 0) continue;
      final total = bestB + bestD;
      if (total > best) {
        best = total;
        quad = [h[i], h[bi], h[j], h[di]];
      }
    }
  }
  return quad == null ? null : Quad.ordered(quad);
}

/// Schnittpunkt zweier Geraden (Punkt + Richtung); null bei parallelen.
Offset? intersectLines(Offset p1, Offset d1, Offset p2, Offset d2) {
  final den = cross(d1, d2);
  if (den.abs() < 1e-9) return null;
  final t = cross(p2 - p1, d2) / den;
  return p1 + d1 * t;
}

/// Ausgleichsgerade durch Punkte (Hauptachse): (Schwerpunkt, Richtung).
(Offset, Offset)? fitLine(List<Offset> pts) {
  if (pts.length < 2) return null;
  var c = Offset.zero;
  for (final p in pts) {
    c += p;
  }
  c = c / pts.length.toDouble();
  var sxx = 0.0, sxy = 0.0, syy = 0.0;
  for (final p in pts) {
    final d = p - c;
    sxx += d.dx * d.dx;
    sxy += d.dx * d.dy;
    syy += d.dy * d.dy;
  }
  final angle = 0.5 * math.atan2(2 * sxy, sxx - syy);
  return (c, Offset(math.cos(angle), math.sin(angle)));
}
