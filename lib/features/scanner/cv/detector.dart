import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'quad.dart';
import 'raster.dart';

/// Ergebnis der Dokumenterkennung in einem (kleinen) Kamerabild.
class Detection {
  const Detection({
    required this.quad,
    required this.score,
    required this.coverage,
    required this.sharpness,
    required this.brightness,
    required this.frameWidth,
    required this.frameHeight,
  });

  /// Ecken in Pixeln des analysierten Bildes.
  final Quad quad;

  /// 0…1: wie sicher die Form ein Blatt ist.
  final double score;

  /// Anteil des Bildes, den das Blatt bedeckt.
  final double coverage;

  /// Varianz des Laplace-Filters im Blatt (größer = schärfer).
  final double sharpness;

  /// Mittlere Helligkeit im Blatt (0…255).
  final double brightness;

  final int frameWidth;
  final int frameHeight;

  /// Ecken relativ zum Bild (0…1).
  Quad get normalized => quad.scale(1 / frameWidth, 1 / frameHeight);
}

/// Größe, auf die Kamerabilder für die Live-Erkennung verkleinert werden.
const kDetectionSide = 360;

/// Sucht das größte, deutlich viereckige Blatt im Bild.
///
/// Zwei Wege ergänzen sich: (1) helle, farblose Flächen (Papier auf
/// dunklerem Grund) und (2) von Kanten umschlossene Flächen (Papier auf
/// hellem Grund). Für jede Fläche wird die konvexe Hülle bestimmt, das
/// größte einbeschriebene Viereck gesucht und dessen Kanten an den
/// Randpunkten nachgeschärft.
Detection? detectDocument(RgbaImage input) {
  final img = downscaleRgba(input, kDetectionSide);
  final w = img.width, h = img.height;
  final n = w * h;
  if (w < 16 || h < 16) return null;
  final d = img.data;

  // Helligkeit und „Papierhaftigkeit“ (hell, wenig Farbe).
  final gray = Uint8List(n);
  final white = Uint8List(n);
  for (var i = 0, j = 0; i < n; i++, j += 4) {
    final r = d[j], g = d[j + 1], b = d[j + 2];
    final y = luma(r, g, b);
    final mx = math.max(r, math.max(g, b));
    final mn = math.min(r, math.min(g, b));
    gray[i] = y;
    white[i] = (y - (mx - mn) * 0.8).clamp(0, 255).round();
  }
  final grayImg = boxBlur(GrayImage(w, h, gray), 1);
  final whiteImg = boxBlur(GrayImage(w, h, white), 2);

  final candidates = <_Candidate>[];

  // (1) Helle Fläche nach Otsu.
  final hist = List<int>.filled(256, 0);
  for (final v in whiteImg.data) {
    hist[v]++;
  }
  final t = otsu(hist);
  final bright = Uint8List(n);
  for (var i = 0; i < n; i++) {
    bright[i] = whiteImg.data[i] > t ? 1 : 0;
  }
  candidates.addAll(_regions(_close(bright, w, h), w, h));

  // (2) Von Kanten umschlossene Flächen.
  final mag = _sobel(grayImg);
  final mh = List<int>.filled(256, 0);
  for (final v in mag) {
    mh[v]++;
  }
  final et = math.max(14, otsu(mh));
  final edges = Uint8List(n);
  for (var i = 0; i < n; i++) {
    edges[i] = mag[i] > et ? 1 : 0;
  }
  final grown = _dilate(edges, w, h);
  final open = Uint8List(n);
  for (var i = 0; i < n; i++) {
    open[i] = grown[i] == 1 ? 0 : 1;
  }
  candidates.addAll(_regions(open, w, h, grow: 1));

  Detection? best;
  for (final c in candidates) {
    final det = _evaluate(c, grayImg, w, h);
    if (det != null && (best == null || det.score > best.score)) best = det;
  }
  if (best == null) return null;
  // Zurück in Koordinaten des Eingangsbildes.
  final sx = input.width / w, sy = input.height / h;
  return Detection(
    quad: best.quad.scale(sx, sy),
    score: best.score,
    coverage: best.coverage,
    sharpness: best.sharpness,
    brightness: best.brightness,
    frameWidth: input.width,
    frameHeight: input.height,
  );
}

class _Candidate {
  _Candidate(this.area, this.boundary, this.borderPixels, this.grow);
  final int area;
  final List<Offset> boundary;
  final int borderPixels;

  /// Um wie viele Pixel die Fläche nach außen wächst (Kanten-Weg: die
  /// Kante selbst gehört zum Blatt).
  final double grow;
}

Uint8List _sobel(GrayImage g) {
  final w = g.width, h = g.height, s = g.data;
  final out = Uint8List(w * h);
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final i = y * w + x;
      final gx =
          (s[i - w + 1] + 2 * s[i + 1] + s[i + w + 1]) -
          (s[i - w - 1] + 2 * s[i - 1] + s[i + w - 1]);
      final gy =
          (s[i + w - 1] + 2 * s[i + w] + s[i + w + 1]) -
          (s[i - w - 1] + 2 * s[i - w] + s[i - w + 1]);
      out[i] = math.min(255, (gx.abs() + gy.abs()) >> 2);
    }
  }
  return out;
}

Uint8List _dilate(Uint8List m, int w, int h) {
  final out = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var v = 0;
      for (var dy = -1; dy <= 1 && v == 0; dy++) {
        final yy = y + dy;
        if (yy < 0 || yy >= h) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx;
          if (xx < 0 || xx >= w) continue;
          if (m[yy * w + xx] == 1) {
            v = 1;
            break;
          }
        }
      }
      out[y * w + x] = v;
    }
  }
  return out;
}

Uint8List _erode(Uint8List m, int w, int h) {
  final inv = Uint8List(w * h);
  for (var i = 0; i < m.length; i++) {
    inv[i] = 1 - m[i];
  }
  final d = _dilate(inv, w, h);
  for (var i = 0; i < d.length; i++) {
    d[i] = 1 - d[i];
  }
  return d;
}

Uint8List _close(Uint8List m, int w, int h) => _erode(_dilate(m, w, h), w, h);

/// Zusammenhängende Flächen (4er-Nachbarschaft) mit Randpunkten.
List<_Candidate> _regions(Uint8List mask, int w, int h, {double grow = 0}) {
  final n = w * h;
  final labels = Int32List(n);
  final stack = Int32List(n);
  final minArea = n * 0.06;
  final out = <_Candidate>[];
  var label = 0;
  for (var start = 0; start < n; start++) {
    if (mask[start] == 0 || labels[start] != 0) continue;
    label++;
    var sp = 0;
    stack[sp++] = start;
    labels[start] = label;
    var area = 0;
    final members = <int>[];
    while (sp > 0) {
      final i = stack[--sp];
      area++;
      members.add(i);
      final x = i % w, y = i ~/ w;
      if (x > 0 && mask[i - 1] == 1 && labels[i - 1] == 0) {
        labels[i - 1] = label;
        stack[sp++] = i - 1;
      }
      if (x < w - 1 && mask[i + 1] == 1 && labels[i + 1] == 0) {
        labels[i + 1] = label;
        stack[sp++] = i + 1;
      }
      if (y > 0 && mask[i - w] == 1 && labels[i - w] == 0) {
        labels[i - w] = label;
        stack[sp++] = i - w;
      }
      if (y < h - 1 && mask[i + w] == 1 && labels[i + w] == 0) {
        labels[i + w] = label;
        stack[sp++] = i + w;
      }
    }
    if (area < minArea) continue;
    final boundary = <Offset>[];
    var border = 0;
    for (final i in members) {
      final x = i % w, y = i ~/ w;
      final onBorder = x == 0 || y == 0 || x == w - 1 || y == h - 1;
      if (onBorder) border++;
      if (onBorder ||
          labels[i - 1] != label ||
          labels[i + 1] != label ||
          labels[i - w] != label ||
          labels[i + w] != label) {
        boundary.add(Offset(x + 0.5, y + 0.5));
      }
    }
    out.add(_Candidate(area, boundary, border, grow));
  }
  return out;
}

Detection? _evaluate(_Candidate c, GrayImage gray, int w, int h) {
  final total = w * h;
  // Blatt muss ganz im Bild liegen (höchstens wenige Randpixel).
  if (c.borderPixels > c.boundary.length * 0.04 + 2) return null;
  final hull = convexHull(c.boundary);
  final hullArea = polygonArea(hull).abs();
  if (hullArea < total * 0.06) return null;
  // Fläche zu zerklüftet? (Text- und Bildlöcher sind erlaubt.)
  if (c.area / hullArea < 0.45) return null;
  var quad = maxAreaQuad(hull);
  if (quad == null) return null;
  final fill = quad.area / hullArea;
  if (fill < 0.86) return null;
  quad = _refine(quad, hull, c.boundary) ?? quad;
  if (c.grow > 0) quad = _expand(quad, c.grow);
  if (!quad.isConvex) return null;
  final (lo, hi) = quad.angleRange;
  if (lo < 40 || hi > 140) return null;
  final coverage = quad.area / total;
  if (coverage < 0.06 || coverage > 0.985) return null;
  // Ecken dürfen nicht weit außerhalb liegen.
  for (final p in quad.points) {
    if (p.dx < -2 || p.dy < -2 || p.dx > w + 2 || p.dy > h + 2) return null;
  }
  final angleScore = 1 - ((90 - lo).abs() + (hi - 90).abs()) / 100;
  final score =
      (math.pow(fill, 4) *
              angleScore.clamp(0.2, 1.0) *
              math.min(1.0, coverage / 0.25 + 0.4))
          .clamp(0.0, 1.0)
          .toDouble();
  final (sharp, bright) = _quality(gray, quad);
  return Detection(
    quad: quad,
    score: score,
    coverage: coverage,
    sharpness: sharp,
    brightness: bright,
    frameWidth: w,
    frameHeight: h,
  );
}

/// Schiebt die Kanten um [d] Pixel nach außen.
Quad _expand(Quad q, double d) {
  final c = q.center;
  return q.map((p) {
    final v = p - c;
    final len = v.distance;
    return len < 1e-6 ? p : p + v / len * (d * 1.41);
  });
}

/// Passt jede Kante als Ausgleichsgerade an die nahen Randpunkte an.
Quad? _refine(Quad q, List<Offset> hull, List<Offset> boundary) {
  final lines = <(Offset, Offset)>[];
  for (var k = 0; k < 4; k++) {
    final a = q.points[k], b = q.points[(k + 1) % 4];
    final ab = b - a;
    final len = ab.distance;
    if (len < 4) return null;
    final u = ab / len;
    final nrm = Offset(-u.dy, u.dx);
    final tol = math.max(1.6, len * 0.02);
    final pts = <Offset>[];
    for (final p in boundary) {
      final rel = p - a;
      final t = (rel.dx * u.dx + rel.dy * u.dy) / len;
      if (t < 0.1 || t > 0.9) continue;
      final dist = rel.dx * nrm.dx + rel.dy * nrm.dy;
      if (dist.abs() <= tol) pts.add(p);
    }
    if (pts.length < 6) return null;
    final line = fitLine(pts);
    if (line == null) return null;
    lines.add(line);
  }
  final pts = <Offset>[];
  for (var k = 0; k < 4; k++) {
    final prev = lines[(k + 3) % 4], cur = lines[k];
    final p = intersectLines(prev.$1, prev.$2, cur.$1, cur.$2);
    if (p == null) return null;
    if ((p - q.points[k]).distance > q.diagonal * 0.08) return null;
    pts.add(p);
  }
  return Quad(pts);
}

/// Schärfe (Laplace-Varianz) und Helligkeit im inneren Bereich des Blatts.
(double, double) _quality(GrayImage g, Quad q) {
  final c = q.center;
  final inner = q.map((p) => Offset.lerp(c, p, 0.8)!);
  var minX = g.width, minY = g.height, maxX = 0, maxY = 0;
  for (final p in inner.points) {
    minX = math.min(minX, p.dx.floor());
    minY = math.min(minY, p.dy.floor());
    maxX = math.max(maxX, p.dx.ceil());
    maxY = math.max(maxY, p.dy.ceil());
  }
  minX = minX.clamp(1, g.width - 2);
  maxX = maxX.clamp(1, g.width - 2);
  minY = minY.clamp(1, g.height - 2);
  maxY = maxY.clamp(1, g.height - 2);
  var n = 0;
  var sum = 0.0, sum2 = 0.0, bright = 0.0;
  final w = g.width, s = g.data;
  for (var y = minY; y <= maxY; y += 1) {
    for (var x = minX; x <= maxX; x += 1) {
      final i = y * w + x;
      final lap = 4 * s[i] - s[i - 1] - s[i + 1] - s[i - w] - s[i + w];
      sum += lap;
      sum2 += lap * lap;
      bright += s[i];
      n++;
    }
  }
  if (n == 0) return (0, 0);
  final mean = sum / n;
  return (sum2 / n - mean * mean, bright / n);
}
