import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset;

import 'quad.dart';
import 'raster.dart';

/// Projektive Abbildung (3×3, h33 = 1).
class Homography {
  Homography(this.m);

  final List<double> m;

  Offset apply(Offset p) {
    final w = m[6] * p.dx + m[7] * p.dy + 1;
    return Offset(
      (m[0] * p.dx + m[1] * p.dy + m[2]) / w,
      (m[3] * p.dx + m[4] * p.dy + m[5]) / w,
    );
  }

  /// Bildet die vier Punkte [from] auf [to] ab.
  static Homography? solve(List<Offset> from, List<Offset> to) {
    final a = List.generate(8, (_) => List<double>.filled(9, 0));
    for (var i = 0; i < 4; i++) {
      final x = from[i].dx, y = from[i].dy;
      final u = to[i].dx, v = to[i].dy;
      a[2 * i]
        ..[0] = x
        ..[1] = y
        ..[2] = 1
        ..[6] = -u * x
        ..[7] = -u * y
        ..[8] = u;
      a[2 * i + 1]
        ..[3] = x
        ..[4] = y
        ..[5] = 1
        ..[6] = -v * x
        ..[7] = -v * y
        ..[8] = v;
    }
    // Gauß-Elimination mit Spaltenpivot.
    for (var c = 0; c < 8; c++) {
      var piv = c;
      for (var r = c + 1; r < 8; r++) {
        if (a[r][c].abs() > a[piv][c].abs()) piv = r;
      }
      if (a[piv][c].abs() < 1e-12) return null;
      final tmp = a[c];
      a[c] = a[piv];
      a[piv] = tmp;
      for (var r = 0; r < 8; r++) {
        if (r == c) continue;
        final f = a[r][c] / a[c][c];
        if (f == 0) continue;
        for (var k = c; k < 9; k++) {
          a[r][k] -= f * a[c][k];
        }
      }
    }
    return Homography([for (var i = 0; i < 8; i++) a[i][8] / a[i][i]]);
  }
}

/// Entzerrt das Viereck [q] aus [src] zu einem Rechteck [outW]×[outH]
/// (bilinear interpoliert).
RgbaImage warpPerspective(RgbaImage src, Quad q, int outW, int outH) {
  final dst = [
    const Offset(0, 0),
    Offset(outW.toDouble(), 0),
    Offset(outW.toDouble(), outH.toDouble()),
    Offset(0, outH.toDouble()),
  ];
  final hmg = Homography.solve(dst, q.points);
  final out = Uint8List(outW * outH * 4);
  if (hmg == null) return RgbaImage(outW, outH, out);
  final m = hmg.m;
  final sw = src.width, sh = src.height, s = src.data;
  final maxX = sw - 1.0001, maxY = sh - 1.0001;
  var o = 0;
  for (var y = 0; y < outH; y++) {
    final fy = y + 0.5;
    // Zähler/Nenner wachsen je Pixel linear.
    var nx = m[0] * 0.5 + m[1] * fy + m[2];
    var ny = m[3] * 0.5 + m[4] * fy + m[5];
    var dw = m[6] * 0.5 + m[7] * fy + 1;
    for (var x = 0; x < outW; x++) {
      var sx = nx / dw - 0.5;
      var sy = ny / dw - 0.5;
      if (sx < 0) sx = 0;
      if (sy < 0) sy = 0;
      if (sx > maxX) sx = maxX;
      if (sy > maxY) sy = maxY;
      final x0 = sx.toInt(), y0 = sy.toInt();
      final ax = sx - x0, ay = sy - y0;
      final i00 = (y0 * sw + x0) * 4;
      final i01 = i00 + 4;
      final i10 = i00 + sw * 4;
      final i11 = i10 + 4;
      final w00 = (1 - ax) * (1 - ay), w01 = ax * (1 - ay);
      final w10 = (1 - ax) * ay, w11 = ax * ay;
      out[o] = (s[i00] * w00 + s[i01] * w01 + s[i10] * w10 + s[i11] * w11)
          .round();
      out[o + 1] =
          (s[i00 + 1] * w00 +
                  s[i01 + 1] * w01 +
                  s[i10 + 1] * w10 +
                  s[i11 + 1] * w11)
              .round();
      out[o + 2] =
          (s[i00 + 2] * w00 +
                  s[i01 + 2] * w01 +
                  s[i10 + 2] * w10 +
                  s[i11 + 2] * w11)
              .round();
      out[o + 3] = 255;
      o += 4;
      nx += m[0];
      ny += m[3];
      dw += m[6];
    }
  }
  return RgbaImage(outW, outH, out);
}

/// Schärft die Ecken an einem größeren Bild nach: Entlang jeder Kante wird
/// quer zur Kante nach dem stärksten Helligkeitssprung gesucht und eine
/// Gerade hindurchgelegt. [search] ist der Suchradius in Pixeln von [gray].
Quad refineQuadOnGray(GrayImage gray, Quad q, {double search = 10}) {
  final lines = <(Offset, Offset)>[];
  final c = q.center;
  for (var k = 0; k < 4; k++) {
    final a = q.points[k], b = q.points[(k + 1) % 4];
    final ab = b - a;
    final len = ab.distance;
    if (len < 10) return q;
    final u = ab / len;
    var nrm = Offset(-u.dy, u.dx);
    // Normale nach außen richten.
    final mid = (a + b) / 2;
    if ((mid + nrm - c).distance < (mid - c).distance) nrm = -nrm;
    final pts = <Offset>[];
    const samples = 40;
    for (var i = 0; i < samples; i++) {
      final t = 0.08 + 0.84 * i / (samples - 1);
      final p = a + ab * t;
      var best = 0.0;
      Offset? bestP;
      for (var s = -search; s <= search; s += 0.5) {
        final q0 = p + nrm * (s - 1);
        final q1 = p + nrm * (s + 1);
        // Innen hell, außen dunkler (oder umgekehrt): Betrag zählt.
        final diff = (gray.sample(q0.dx, q0.dy) - gray.sample(q1.dx, q1.dy))
            .abs();
        if (diff > best) {
          best = diff;
          bestP = p + nrm * s;
        }
      }
      if (bestP != null && best > 8) pts.add(bestP);
    }
    if (pts.length < 10) return q;
    // Ausreißer entfernen und neu anpassen.
    var line = fitLine(pts)!;
    for (var iter = 0; iter < 2; iter++) {
      final (p0, dir) = line;
      final n2 = Offset(-dir.dy, dir.dx);
      final dists = [
        for (final p in pts) ((p - p0).dx * n2.dx + (p - p0).dy * n2.dy).abs(),
      ];
      final sorted = [...dists]..sort();
      final cutoff = math.max(1.5, sorted[sorted.length ~/ 2] * 2.5);
      final kept = [
        for (var i = 0; i < pts.length; i++)
          if (dists[i] <= cutoff) pts[i],
      ];
      if (kept.length < 8) break;
      line = fitLine(kept)!;
    }
    lines.add(line);
  }
  final out = <Offset>[];
  for (var k = 0; k < 4; k++) {
    final prev = lines[(k + 3) % 4], cur = lines[k];
    final p = intersectLines(prev.$1, prev.$2, cur.$1, cur.$2);
    if (p == null || (p - q.points[k]).distance > search * 2.5) return q;
    out.add(p);
  }
  final r = Quad(out);
  return r.isConvex ? r : q;
}
