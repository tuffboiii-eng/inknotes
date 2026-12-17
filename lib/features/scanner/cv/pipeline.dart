import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'detector.dart';
import 'enhance.dart';
import 'quad.dart';
import 'raster.dart';
import 'warp.dart';

/// Längste Seite, auf die Aufnahmen begrenzt werden (Speicher, Tempo).
const kMaxCaptureSide = 3264;

/// Größte Seitenlänge für Seiten aus Apples Dokumentenscanner (schon
/// entzerrt, oft höher aufgelöst).
const kMaxScannedSide = 3600;

/// Größe, auf der die Ecken nach der Aufnahme nachgeschärft werden.
const kRefineSide = 1200;

/// Bestimmt die Ecken in einer Aufnahme: aus der Live-Erkennung
/// ([liveNormalized], 0…1), sonst neu erkannt, sonst fast das ganze Bild.
/// Die Kanten werden an einem mittelgroßen Bild genau angepasst.
(Quad, bool) locateDocument(RgbaImage capture, {Quad? liveNormalized}) {
  var detected = true;
  Quad quad;
  if (liveNormalized != null) {
    quad = liveNormalized.scale(
      capture.width.toDouble(),
      capture.height.toDouble(),
    );
  } else {
    final d = detectDocument(capture);
    if (d != null) {
      quad = d.quad;
    } else {
      detected = false;
      quad = fullFrameQuad(capture.width, capture.height);
    }
  }
  if (detected) {
    final mid = downscaleRgba(capture, kRefineSide);
    final s = mid.width / capture.width;
    final gray = boxBlur(toGray(mid), 1);
    final refined = refineQuadOnGray(
      gray,
      quad.scale(s),
      search: math.max(6, mid.longSide * 0.012),
    );
    quad = refined.scale(1 / s);
  }
  return (_clampTo(quad, capture.width, capture.height), detected);
}

/// Fast das ganze Bild (kleiner Rand), wenn kein Blatt gefunden wurde.
Quad fullFrameQuad(int w, int h) {
  final m = math.min(w, h) * 0.03;
  return Quad.fromRect(m, m, w - m, h - m);
}

Quad _clampTo(Quad q, int w, int h) => q.map(
  (p) => Offset(p.dx.clamp(0.0, w.toDouble()), p.dy.clamp(0.0, h.toDouble())),
);

/// Entzerrt, dreht und verbessert eine Aufnahme.
RgbaImage renderScan(
  RgbaImage capture,
  Quad quad, {
  int quarterTurns = 0,
  ScanFilter filter = ScanFilter.auto,
  // A4 mit 300 dpi.
  double maxLongSide = 3508,
  int paper = 0xFFFFFFFF,
}) {
  final size = quad.outputSize(
    maxLongSide: maxLongSide,
    center: Offset(capture.width / 2, capture.height / 2),
  );
  final flat = warpPerspective(
    capture,
    quad,
    size.width.round(),
    size.height.round(),
  );
  final turned = rotateQuarter(flat, quarterTurns);
  return enhanceScan(turned, filter, paper: paper);
}
