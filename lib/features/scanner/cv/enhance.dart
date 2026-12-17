import 'dart:math' as math;
import 'dart:typed_data';

import 'raster.dart';

/// Bildverbesserung für gescannte Seiten.
enum ScanFilter {
  /// Wählt Farbe oder Graustufen je nach Inhalt.
  auto,

  /// Farben bleiben, Papier wird weiß, Schatten verschwinden.
  color,

  /// Saubere Graustufen.
  grayscale,

  /// Kontrastreich zum Drucken.
  blackWhite,

  /// Nur entzerrt, sonst unverändert.
  original,

  /// Nur die Schrift: Papier, Schatten und Grauschleier werden entfernt,
  /// die Striche (in ihrer Farbe) liegen auf einem sauberen leeren Blatt.
  inkOnly,
}

/// Reihenfolge der Filter in der Auswahl.
const kScanFilterOrder = [
  ScanFilter.inkOnly,
  ScanFilter.auto,
  ScanFilter.color,
  ScanFilter.grayscale,
  ScanFilter.blackWhite,
  ScanFilter.original,
];

/// Wendet [filter] auf das entzerrte Blatt an. Inhalte (Handschrift, Druck,
/// Formeln, Zeichnungen) bleiben erhalten – es wird nur die Beleuchtung
/// ausgeglichen und der Kontrast verbessert.
/// [paper] (ARGB) ist die Blattfarbe für [ScanFilter.inkOnly].
RgbaImage enhanceScan(
  RgbaImage src,
  ScanFilter filter, {
  int paper = 0xFFFFFFFF,
}) {
  if (filter == ScanFilter.original) return src;
  final norm = _normalizeIllumination(src);
  if (filter == ScanFilter.inkOnly) return _inkOnly(norm, paper);
  final f = filter == ScanFilter.auto ? autoFilterFor(norm) : filter;
  return switch (f) {
    ScanFilter.color => _color(norm),
    ScanFilter.grayscale => _grayscale(norm),
    ScanFilter.blackWhite => _blackWhite(norm),
    _ => _color(norm),
  };
}

/// Farbig, wenn nennenswert Farbe auf dem Blatt ist (Markierungen, bunte
/// Stifte, Bilder), sonst Graustufen.
ScanFilter autoFilterFor(RgbaImage norm) {
  final d = norm.data;
  final n = norm.width * norm.height;
  var colored = 0, content = 0;
  final step = math.max(1, n ~/ 200000);
  for (var i = 0; i < n; i += step) {
    final j = i * 4;
    final r = d[j], g = d[j + 1], b = d[j + 2];
    final y = luma(r, g, b);
    if (y > 235) continue;
    content++;
    final sat = math.max(r, math.max(g, b)) - math.min(r, math.min(g, b));
    if (sat > 40) colored++;
  }
  final sampled = n / step;
  // Großzügig: Kamerabilder haben eine reduzierte Farbauflösung, dünne
  // farbige Striche verlieren Sättigung. Farbe fälschlich zu behalten ist
  // harmlos, Farbe zu verlieren nicht.
  return colored > sampled * 0.002 && colored > content * 0.015
      ? ScanFilter.color
      : ScanFilter.grayscale;
}

/// Schätzt die Papierfarbe in groben Blöcken (hellste Pixel je Block),
/// glättet sie und teilt jedes Pixel dadurch: gleicht Schatten,
/// ungleichmäßiges Licht und Farbstich aus; das Papier wird weiß.
RgbaImage _normalizeIllumination(RgbaImage src) {
  final w = src.width, h = src.height, s = src.data;
  final bs = math.max(8, (math.max(w, h) / 40).round());
  final gw = (w / bs).ceil(), gh = (h / bs).ceil();
  final bgR = Float64List(gw * gh);
  final bgG = Float64List(gw * gh);
  final bgB = Float64List(gw * gh);
  final hist = Int32List(256);
  for (var gy = 0; gy < gh; gy++) {
    final y0 = gy * bs, y1 = math.min(h, y0 + bs);
    for (var gx = 0; gx < gw; gx++) {
      final x0 = gx * bs, x1 = math.min(w, x0 + bs);
      hist.fillRange(0, 256, 0);
      var count = 0;
      final step = bs > 24 ? 2 : 1;
      for (var y = y0; y < y1; y += step) {
        var i = (y * w + x0) * 4;
        for (var x = x0; x < x1; x += step) {
          hist[luma(s[i], s[i + 1], s[i + 2])]++;
          count++;
          i += 4 * step;
        }
      }
      // 90. Perzentil der Helligkeit = Papier in diesem Block.
      var acc = 0, thr = 255;
      final target = count * 0.10;
      for (var v = 255; v >= 0; v--) {
        acc += hist[v];
        if (acc >= target) {
          thr = v;
          break;
        }
      }
      var r = 0, g = 0, b = 0, k = 0;
      for (var y = y0; y < y1; y += step) {
        var i = (y * w + x0) * 4;
        for (var x = x0; x < x1; x += step) {
          if (luma(s[i], s[i + 1], s[i + 2]) >= thr) {
            r += s[i];
            g += s[i + 1];
            b += s[i + 2];
            k++;
          }
          i += 4 * step;
        }
      }
      final gi = gy * gw + gx;
      k = math.max(k, 1);
      bgR[gi] = r / k;
      bgG[gi] = g / k;
      bgB[gi] = b / k;
    }
  }
  // Blöcke voller Inhalt (große Bilder, dunkle Flächen) vom hellen Umfeld
  // übernehmen, dann glätten.
  for (final grid in [bgR, bgG, bgB]) {
    final mx = _gridMax(grid, gw, gh);
    for (var i = 0; i < grid.length; i++) {
      if (grid[i] < mx[i] * 0.82) grid[i] = mx[i] * 0.95;
    }
    _gridBlur(grid, gw, gh);
    _gridBlur(grid, gw, gh);
  }
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    final fy = ((y + 0.5) / bs - 0.5).clamp(0.0, gh - 1.0);
    final y0 = fy.floor(), y1 = math.min(gh - 1, y0 + 1);
    final ay = fy - y0;
    for (var x = 0; x < w; x++) {
      final fx = ((x + 0.5) / bs - 0.5).clamp(0.0, gw - 1.0);
      final x0 = fx.floor(), x1 = math.min(gw - 1, x0 + 1);
      final ax = fx - x0;
      final i00 = y0 * gw + x0, i01 = y0 * gw + x1;
      final i10 = y1 * gw + x0, i11 = y1 * gw + x1;
      final w00 = (1 - ax) * (1 - ay), w01 = ax * (1 - ay);
      final w10 = (1 - ax) * ay, w11 = ax * ay;
      final br =
          bgR[i00] * w00 + bgR[i01] * w01 + bgR[i10] * w10 + bgR[i11] * w11;
      final bg =
          bgG[i00] * w00 + bgG[i01] * w01 + bgG[i10] * w10 + bgG[i11] * w11;
      final bb =
          bgB[i00] * w00 + bgB[i01] * w01 + bgB[i10] * w10 + bgB[i11] * w11;
      final o = (y * w + x) * 4;
      out[o] = math.min(255, s[o] * 255 / math.max(br, 24)).round();
      out[o + 1] = math.min(255, s[o + 1] * 255 / math.max(bg, 24)).round();
      out[o + 2] = math.min(255, s[o + 2] * 255 / math.max(bb, 24)).round();
      out[o + 3] = 255;
    }
  }
  return RgbaImage(w, h, out);
}

Float64List _gridMax(Float64List g, int w, int h) {
  final out = Float64List(g.length);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var m = 0.0;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx, yy = y + dy;
          if (xx < 0 || yy < 0 || xx >= w || yy >= h) continue;
          m = math.max(m, g[yy * w + xx]);
        }
      }
      out[y * w + x] = m;
    }
  }
  return out;
}

void _gridBlur(Float64List g, int w, int h) {
  final tmp = Float64List.fromList(g);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      var s = 0.0, n = 0;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx, yy = y + dy;
          if (xx < 0 || yy < 0 || xx >= w || yy >= h) continue;
          s += tmp[yy * w + xx];
          n++;
        }
      }
      g[y * w + x] = s / n;
    }
  }
}

/// Tonwertkurve: Papier ganz weiß, Schrift satt, Zwischentöne bleiben.
int _levels(double v) {
  const black = 18.0, white = 236.0;
  final t = ((v - black) / (white - black)).clamp(0.0, 1.0);
  // Leichte S-Kurve für mehr Kontrast ohne harte Kanten.
  final c = t < 0.5 ? 2 * t * t : 1 - 2 * (1 - t) * (1 - t);
  return ((0.35 * t + 0.65 * c) * 255).round();
}

/// Weichgezeichnete Helligkeit (3×3) zum Nachschärfen.
Uint8List _blurredLuma(RgbaImage img) {
  final g = toGray(img);
  return boxBlur(g, 1).data;
}

RgbaImage _color(RgbaImage norm) {
  final w = norm.width, h = norm.height, s = norm.data;
  final blur = _blurredLuma(norm);
  final out = Uint8List(w * h * 4);
  for (var i = 0, j = 0; i < w * h; i++, j += 4) {
    final r = s[j], g = s[j + 1], b = s[j + 2];
    final y = luma(r, g, b);
    // Nachschärfen (Unscharfmaske) auf die Helligkeit.
    final sharp = 0.6 * (y - blur[i]);
    final ly = _levels(y + sharp).toDouble();
    // Farbe relativ zur Helligkeit erhalten, leicht kräftiger.
    final k = y > 0 ? ly / y : 1.0;
    double ch(int c) => (ly + (c * k - ly) * 1.15).clamp(0, 255);
    out[j] = ch(r).round();
    out[j + 1] = ch(g).round();
    out[j + 2] = ch(b).round();
    out[j + 3] = 255;
  }
  return RgbaImage(w, h, out);
}

RgbaImage _grayscale(RgbaImage norm) {
  final w = norm.width, h = norm.height, s = norm.data;
  final blur = _blurredLuma(norm);
  final out = Uint8List(w * h * 4);
  for (var i = 0, j = 0; i < w * h; i++, j += 4) {
    final y = luma(s[j], s[j + 1], s[j + 2]);
    final v = _levels(y + 0.7 * (y - blur[i]));
    out[j] = v;
    out[j + 1] = v;
    out[j + 2] = v;
    out[j + 3] = 255;
  }
  return RgbaImage(w, h, out);
}

/// Schwarzweiß mit weichem Übergang: helle Bleistiftstriche werden grau
/// statt zu verschwinden.
RgbaImage _blackWhite(RgbaImage norm) {
  final w = norm.width, h = norm.height, s = norm.data;
  final blur = _blurredLuma(norm);
  final out = Uint8List(w * h * 4);
  const lo = 150.0, hi = 218.0;
  for (var i = 0, j = 0; i < w * h; i++, j += 4) {
    final y = luma(s[j], s[j + 1], s[j + 2]);
    final v = y + 0.8 * (y - blur[i]);
    final t = ((v - lo) / (hi - lo)).clamp(0.0, 1.0);
    final o = (t * t * (3 - 2 * t) * 255).round();
    out[j] = o;
    out[j + 1] = o;
    out[j + 2] = o;
    out[j + 3] = 255;
  }
  return RgbaImage(w, h, out);
}

/// Löst die Schrift vom Papier: jede Stelle bekommt eine Deckkraft aus
/// Dunkelheit und Farbsättigung, einzelne Störpixel fallen weg, dünne
/// Striche werden leicht verstärkt; die Tinte (kräftiger, in ihrer Farbe)
/// wird dann auf ein leeres Blatt in [paper] gesetzt.
RgbaImage _inkOnly(RgbaImage norm, int paper) {
  final w = norm.width, h = norm.height, s = norm.data;
  final n = w * h;
  final a = Float32List(n);
  for (var i = 0, j = 0; i < n; i++, j += 4) {
    final r = s[j], g = s[j + 1], b = s[j + 2];
    final d = 255 - luma(r, g, b);
    final sat = math.max(r, math.max(g, b)) - math.min(r, math.min(g, b));
    final v = math.max(d, sat * 0.9);
    final t = ((v - 12) / (70 - 12)).clamp(0.0, 1.0);
    a[i] = t * t * (3 - 2 * t);
  }
  // Rand des Blatts (Papierkante, Tischreste) ausblenden.
  final m = math.max(2, (math.max(w, h) * 0.008).round());
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (x < m || y < m || x >= w - m || y >= h - m) a[y * w + x] = 0;
    }
  }
  // Störpixel entfernen und dünne Striche leicht verstärken.
  final out = Float32List(n);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      var neighbors = 0;
      var maxA = 0.0;
      for (var dy = -1; dy <= 1; dy++) {
        final yy = y + dy;
        if (yy < 0 || yy >= h) continue;
        for (var dx = -1; dx <= 1; dx++) {
          final xx = x + dx;
          if ((dx == 0 && dy == 0) || xx < 0 || xx >= w) continue;
          final v = a[yy * w + xx];
          if (v > 0.12) neighbors++;
          if (v > maxA) maxA = v;
        }
      }
      var v = a[i];
      if (neighbors == 0 || (neighbors < 2 && v < 0.4)) {
        v = 0;
      } else {
        v = math.max(v, 0.5 * maxA);
      }
      out[i] = v;
    }
  }
  final pr = (paper >> 16) & 0xFF, pg = (paper >> 8) & 0xFF, pb = paper & 0xFF;
  final res = Uint8List(n * 4);
  for (var i = 0, j = 0; i < n; i++, j += 4) {
    final t = out[i];
    if (t <= 0) {
      res[j] = pr;
      res[j + 1] = pg;
      res[j + 2] = pb;
    } else {
      // Tinte kräftiger machen, Farbton bleibt.
      double ink(int c) => (255 - (255 - c) * 1.6).clamp(0, 255).toDouble();
      res[j] = (t * ink(s[j]) + (1 - t) * pr).round();
      res[j + 1] = (t * ink(s[j + 1]) + (1 - t) * pg).round();
      res[j + 2] = (t * ink(s[j + 2]) + (1 - t) * pb).round();
    }
    res[j + 3] = 255;
  }
  return RgbaImage(w, h, res);
}
