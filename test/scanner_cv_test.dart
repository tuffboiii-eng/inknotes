import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:inknotes/features/scanner/cv/detector.dart';
import 'package:inknotes/features/scanner/cv/enhance.dart';
import 'package:inknotes/features/scanner/cv/pipeline.dart';
import 'package:inknotes/features/scanner/cv/quad.dart';
import 'package:inknotes/features/scanner/cv/raster.dart';
import 'package:inknotes/features/scanner/cv/warp.dart';

/// Künstliches Foto: Arbeitsblatt (Viereck [paper]) mit Textzeilen auf
/// einem Untergrund, optional mit Schatten und Rauschen.
RgbaImage photo({
  required int w,
  required int h,
  required List<Offset> paper,
  int bg = 60,
  int paperTone = 235,
  bool shadow = false,
  int noise = 6,
  int seed = 1,
  bool texturedBg = false,
}) {
  final rnd = math.Random(seed);
  final img = RgbaImage.blank(w, h);
  final quad = Quad(paper);
  // Bildkoordinaten → Blattkoordinaten (0…1).
  final toPaper = Homography.solve(quad.points, const [
    Offset(0, 0),
    Offset(1, 0),
    Offset(1, 1),
    Offset(0, 1),
  ])!;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = toPaper.apply(Offset(x + 0.5, y + 0.5));
      int r, g, b;
      if (p.dx >= 0 && p.dx <= 1 && p.dy >= 0 && p.dy <= 1) {
        var v = paperTone;
        // Text: Zeilen mit „Wörtern“.
        final line = (p.dy * 30) % 1;
        final word = (p.dx * 14).floor() % 3 != 0;
        if (p.dy > 0.08 &&
            p.dy < 0.92 &&
            p.dx > 0.1 &&
            p.dx < 0.9 &&
            line > 0.45 &&
            line < 0.62 &&
            word) {
          v = 40;
        }
        // Rote Markierung.
        final mark = p.dx > 0.2 && p.dx < 0.35 && p.dy > 0.3 && p.dy < 0.33;
        r = mark ? 220 : v;
        g = mark ? 60 : v;
        b = mark ? 60 : (v - 6).clamp(0, 255);
        if (shadow) {
          final f = 1 - 0.45 * (1 - p.dx).clamp(0.0, 1.0) * (p.dy);
          r = (r * f).round();
          g = (g * f).round();
          b = (b * f).round();
        }
      } else {
        var v = bg;
        if (texturedBg) {
          v = (bg + 18 * math.sin(x / 7) * math.cos(y / 11)).round();
        }
        r = v;
        g = (v * 0.95).round();
        b = (v * 0.9).round();
      }
      final o = (y * w + x) * 4;
      int n(int c) => (c + rnd.nextInt(2 * noise + 1) - noise).clamp(0, 255);
      img.data[o] = n(r);
      img.data[o + 1] = n(g);
      img.data[o + 2] = n(b);
      img.data[o + 3] = 255;
    }
  }
  return img;
}

void expectCorners(Quad found, List<Offset> truth, double tol) {
  for (var i = 0; i < 4; i++) {
    expect(
      (found.points[i] - truth[i]).distance,
      lessThan(tol),
      reason: 'Ecke $i: $found vs $truth',
    );
  }
}

void main() {
  group('Dokumenterkennung', () {
    test('gerades Blatt auf dunklem Tisch', () {
      const paper = [
        Offset(90, 40),
        Offset(250, 40),
        Offset(250, 266),
        Offset(90, 266),
      ];
      final d = detectDocument(photo(w: 340, h: 300, paper: paper))!;
      expectCorners(d.quad, paper, 4);
      expect(d.score, greaterThan(0.5));
    });

    test('schräg fotografiert und gedreht', () {
      const paper = [
        Offset(120, 50),
        Offset(300, 80),
        Offset(270, 300),
        Offset(70, 260),
      ];
      final d = detectDocument(photo(w: 360, h: 340, paper: paper, seed: 3))!;
      expectCorners(d.quad, paper, 5);
    });

    test('weißes Blatt auf hellem Tisch', () {
      const paper = [
        Offset(70, 60),
        Offset(280, 45),
        Offset(295, 300),
        Offset(60, 310),
      ];
      final d = detectDocument(
        photo(w: 360, h: 340, paper: paper, bg: 190, paperTone: 245, seed: 5),
      )!;
      expectCorners(d.quad, paper, 6);
    });

    test('mit Schatten und gemustertem Untergrund', () {
      const paper = [
        Offset(80, 50),
        Offset(270, 60),
        Offset(260, 290),
        Offset(75, 280),
      ];
      final d = detectDocument(
        photo(
          w: 340,
          h: 330,
          paper: paper,
          shadow: true,
          texturedBg: true,
          seed: 7,
        ),
      )!;
      expectCorners(d.quad, paper, 6);
    });

    test('kein Blatt → nichts erkannt', () {
      final img = photo(
        w: 300,
        h: 240,
        paper: const [
          Offset(-50, -50),
          Offset(-40, -50),
          Offset(-40, -40),
          Offset(-50, -40),
        ],
        texturedBg: true,
      );
      expect(detectDocument(img), isNull);
    });

    test('Blatt ragt aus dem Bild → nicht erkannt', () {
      const paper = [
        Offset(120, -40),
        Offset(330, -30),
        Offset(320, 230),
        Offset(110, 220),
      ];
      expect(detectDocument(photo(w: 300, h: 260, paper: paper)), isNull);
    });

    test('große Aufnahme: Ecken werden nachgeschärft', () {
      const paper = [
        Offset(260, 150),
        Offset(880, 210),
        Offset(820, 1010),
        Offset(190, 930),
      ];
      final cap = photo(w: 1080, h: 1160, paper: paper, seed: 9);
      final (q, detected) = locateDocument(cap);
      expect(detected, isTrue);
      expectCorners(q, paper, 4);
    });
  });

  group('Entzerren', () {
    test('Homographie bildet die Ecken genau ab', () {
      const from = [Offset(0, 0), Offset(10, 0), Offset(10, 20), Offset(0, 20)];
      const to = [Offset(3, 4), Offset(40, 9), Offset(35, 70), Offset(1, 60)];
      final h = Homography.solve(from, to)!;
      for (var i = 0; i < 4; i++) {
        expect((h.apply(from[i]) - to[i]).distance, lessThan(1e-6));
      }
    });

    test('Entzerrtes Blatt füllt das Ergebnis ganz aus', () {
      const paper = [
        Offset(120, 50),
        Offset(300, 80),
        Offset(270, 300),
        Offset(70, 260),
      ];
      final cap = photo(w: 360, h: 340, paper: paper, seed: 3);
      final q = Quad(paper);
      final out = renderScan(cap, q, filter: ScanFilter.original);
      // Ecken des Ergebnisses sind Papier (hell), nicht Tisch.
      for (final (x, y) in [
        (3, 3),
        (out.width - 4, 3),
        (3, out.height - 4),
        (out.width - 4, out.height - 4),
      ]) {
        final o = (y * out.width + x) * 4;
        expect(out.data[o], greaterThan(170), reason: 'Ecke ($x, $y)');
      }
    });

    test('Drehen um 90° tauscht Breite und Höhe', () {
      final img = RgbaImage.blank(3, 2);
      img.data[0] = 200; // Pixel (0,0) rot
      final r = rotateQuarter(img, 1);
      expect(r.width, 2);
      expect(r.height, 3);
      expect(r.data[(0 * 2 + 1) * 4], 200); // wandert nach oben rechts
    });
  });

  group('Verbesserung', () {
    RgbaImage shadowed() {
      const paper = [
        Offset(0, 0),
        Offset(300, 0),
        Offset(300, 420),
        Offset(0, 420),
      ];
      return photo(w: 300, h: 420, paper: paper, shadow: true, noise: 3);
    }

    double stat(
      RgbaImage img,
      bool Function(int, int) where, {
      bool dark = false,
    }) {
      var s = 0.0, n = 0;
      for (var y = 0; y < img.height; y++) {
        for (var x = 0; x < img.width; x++) {
          if (!where(x, y)) continue;
          final o = (y * img.width + x) * 4;
          s += luma(img.data[o], img.data[o + 1], img.data[o + 2]);
          n++;
        }
      }
      return s / n;
    }

    test('Schatten weg, Papier weiß, Schrift bleibt', () {
      final src = shadowed();
      for (final f in [
        ScanFilter.color,
        ScanFilter.grayscale,
        ScanFilter.blackWhite,
      ]) {
        final out = enhanceScan(src, f);
        // Papier im Schatten (unten links) und im Licht (oben rechts).
        final shadowPaper = stat(out, (x, y) => x < 25 && y > 380);
        final litPaper = stat(out, (x, y) => x > 275 && y < 25);
        expect(shadowPaper, greaterThan(225), reason: '$f Schatten');
        expect(litPaper, greaterThan(225), reason: '$f Licht');
        // Textzeile (dunkel) bleibt dunkel.
        final text = stat(out, (x, y) {
          final py = y / 420, px = x / 300;
          final line = (py * 30) % 1;
          return py > 0.1 &&
              py < 0.9 &&
              px > 0.12 &&
              px < 0.88 &&
              line > 0.5 &&
              line < 0.57 &&
              (px * 14).floor() % 3 != 0;
        });
        expect(text, lessThan(110), reason: '$f Text');
      }
    });

    test('Automatik erkennt Farbe (rote Markierung)', () {
      final src = shadowed();
      final out = enhanceScan(src, ScanFilter.auto);
      final o = ((0.315 * 420).round() * 300 + (0.27 * 300).round()) * 4;
      expect(out.data[o] - out.data[o + 1], greaterThan(60));
    });

    test(
      'Nur Schrift: leeres Blatt in Papierfarbe, Schrift und Rot bleiben',
      () {
        final src = shadowed();
        const paper = 0xFFFBF6EA;
        final out = enhanceScan(src, ScanFilter.inkOnly, paper: paper);
        // Papier überall exakt in Blattfarbe – auch im Schatten.
        for (final (x, y) in const [(10, 400), (290, 10), (150, 5), (5, 210)]) {
          final o = (y * 300 + x) * 4;
          expect(
            [out.data[o], out.data[o + 1], out.data[o + 2]],
            [0xFB, 0xF6, 0xEA],
            reason: '($x, $y)',
          );
        }
        final text = stat(out, (x, y) {
          final py = y / 420, px = x / 300;
          final line = (py * 30) % 1;
          return py > 0.1 &&
              py < 0.9 &&
              px > 0.12 &&
              px < 0.88 &&
              line > 0.5 &&
              line < 0.57 &&
              (px * 14).floor() % 3 != 0;
        });
        expect(text, lessThan(110));
        final o = ((0.315 * 420).round() * 300 + (0.27 * 300).round()) * 4;
        expect(out.data[o] - out.data[o + 1], greaterThan(60));
      },
    );

    test('Original bleibt unverändert', () {
      final src = shadowed();
      expect(identical(enhanceScan(src, ScanFilter.original), src), isTrue);
    });
  });

  test('Ausgabegröße rastet auf A4 ein', () {
    final q = Quad.fromRect(0, 0, 1000, 1450);
    final s = q.outputSize(maxLongSide: 1414);
    expect(s.height, 1414);
    expect(s.width, 1000);
    // Kein A-/Letter-Format: Verhältnis bleibt, nichts wird vergrößert.
    final free = Quad.fromRect(0, 0, 300, 350).outputSize();
    expect(free.width, 300);
    expect(free.height, 350);
    expect(Uint8List(0), isEmpty);
  });

  test('Seitenverhältnis trotz starker Neigung (Lochkamera)', () {
    const c = Offset(640, 360);
    final diag = math.sqrt(1280 * 1280 + 720 * 720.0);
    for (final f in [0.6 * diag, 0.75 * diag, 1.0 * diag]) {
      for (final t in const [
        [0.0, 0.0, 0.0],
        [0.6, 0.0, 0.1],
        [0.0, 0.5, 0.0],
        [0.5, 0.3, 0.3],
        [0.7, -0.2, -0.2],
      ]) {
        final q = _project(210, 297, t[0], t[1], t[2], 420, f, c);
        final s = q.outputSize(center: c);
        expect(s.height / s.width, closeTo(1.414, 0.01), reason: '$f $t');
      }
    }
  });
}

Quad _project(
  double w,
  double h,
  double tiltX,
  double tiltY,
  double rotZ,
  double dist,
  double f,
  Offset c, {
  Offset shift = Offset.zero,
}) {
  Offset p(double x, double y) {
    // Rechteck zentriert, drehen um Z, dann X, dann Y
    var px = x - w / 2, py = y - h / 2, pz = 0.0;
    final cz = math.cos(rotZ), sz = math.sin(rotZ);
    final x1 = px * cz - py * sz, y1 = px * sz + py * cz;
    final cx = math.cos(tiltX), sx = math.sin(tiltX);
    final y2 = y1 * cx - pz * sx, z2 = y1 * sx + pz * cx;
    final cy = math.cos(tiltY), sy = math.sin(tiltY);
    final x3 = x1 * cy + z2 * sy, z3 = -x1 * sy + z2 * cy;
    final z = z3 + dist;
    return Offset(c.dx + shift.dx + f * x3 / z, c.dy + shift.dy + f * y2 / z);
  }

  return Quad([p(0, 0), p(w, 0), p(w, h), p(0, h)]);
}
