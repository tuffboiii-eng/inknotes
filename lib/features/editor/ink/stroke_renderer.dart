import 'dart:math' as math;
import 'dart:ui';

import 'package:perfect_freehand/perfect_freehand.dart';

import 'stroke.dart';

/// Mindestabstand der Umrisspunkte relativ zur Strichbreite (perfect_freehand
/// „smoothing“): klein = sehr feiner Umriss ohne sichtbare Kanten.
const _outlineDetail = 0.12;

/// Kennlinie für den Stiftdruck (0…1). Normales Schreiben mit dem Apple
/// Pencil liegt nur bei etwa 0,2–0,3 des Maximums; die Wurzel hebt das auf
/// eine mittlere Strichbreite, festes Aufdrücken macht den Strich deutlich
/// dicker, ganz leichtes Schreiben dünner.
double pencilPressureCurve(double raw) =>
    math.sqrt(raw.clamp(0.0, 1.0)).clamp(0.05, 1.0);

/// Glättungs- und Druckparameter je Stiftart (ähnlich echten Stiften).
StrokeOptions strokeOptions(Stroke s, {required bool complete}) {
  final simulate = !s.hasPressure;
  switch (s.tool) {
    case InkTool.shape:
      return StrokeOptions(
        size: s.width,
        thinning: 0,
        simulatePressure: false,
        isComplete: complete,
      );
    case InkTool.highlighter:
      return StrokeOptions(
        size: s.width,
        thinning: 0,
        smoothing: _outlineDetail,
        streamline: 0.6,
        simulatePressure: false,
        start: StrokeEndOptions.start(cap: false),
        end: StrokeEndOptions.end(cap: false),
        isComplete: complete,
      );
    case InkTool.pen:
      return switch (s.penType) {
        PenType.ballpoint => StrokeOptions(
          size: s.width,
          thinning: 0.3,
          smoothing: _outlineDetail,
          streamline: 0.45,
          simulatePressure: simulate,
          isComplete: complete,
        ),
        PenType.fountain => StrokeOptions(
          size: s.width * 1.25,
          thinning: 0.62,
          smoothing: _outlineDetail,
          streamline: 0.45,
          easing: (t) => math.sin(t * math.pi / 2),
          simulatePressure: simulate,
          start: StrokeEndOptions.start(
            taperEnabled: true,
            customTaper: s.width * 2,
          ),
          end: StrokeEndOptions.end(
            taperEnabled: true,
            customTaper: s.width * 3,
          ),
          isComplete: complete,
        ),
        PenType.pencil => StrokeOptions(
          size: s.width,
          thinning: 0.5,
          smoothing: _outlineDetail,
          streamline: 0.35,
          simulatePressure: simulate,
          isComplete: complete,
        ),
        PenType.brush => StrokeOptions(
          size: s.width * 2.4,
          thinning: 0.82,
          smoothing: _outlineDetail,
          streamline: 0.5,
          easing: (t) => t * t * (3 - 2 * t),
          simulatePressure: simulate,
          start: StrokeEndOptions.start(
            taperEnabled: true,
            customTaper: s.width * 6,
          ),
          end: StrokeEndOptions.end(
            taperEnabled: true,
            customTaper: s.width * 8,
          ),
          isComplete: complete,
        ),
      };
  }
}

/// Erzeugt den gefüllten Umriss eines Strichs (Bézier-geglättet).
Path buildStrokePath(Stroke s, {required bool complete}) {
  if (s.tool == InkTool.shape) return _polyline(s);
  final options = strokeOptions(s, complete: complete);
  var points = s.points;
  var hasPressure = s.hasPressure;
  if (options.simulatePressure) {
    // Druck aus der Geschwindigkeit an den gemessenen Punkten schätzen –
    // vor dem Verdichten, sonst wirkten schnelle Striche zu langsam (dick).
    points = simulatePressure(points, options.size);
    hasPressure = true;
    options.simulatePressure = false;
  } else if (hasPressure) {
    // Gemessener Druck zittert von Punkt zu Punkt – geglättet bleibt der
    // Rand des Strichs ruhig statt wellig.
    points = smoothPressure(points);
  }
  final input = densifyPoints(
    points,
    hasPressure: hasPressure,
    step: (s.width * 0.3).clamp(0.25, 1.2),
  );
  final outline = getStroke(input, options: options);
  final path = Path()..fillType = PathFillType.nonZero;
  if (outline.isEmpty) return path;
  if (outline.length < 3) {
    final r = s.width / 2;
    return path..addOval(Rect.fromCircle(center: outline.first, radius: r));
  }
  // Quadratische Kurven durch die Mittelpunkte – weiche Kanten.
  path.moveTo(outline[0].dx, outline[0].dy);
  for (var i = 1; i < outline.length - 1; i++) {
    final p0 = outline[i];
    final p1 = outline[i + 1];
    path.quadraticBezierTo(
      p0.dx,
      p0.dy,
      (p0.dx + p1.dx) / 2,
      (p0.dy + p1.dy) / 2,
    );
  }
  path.close();
  return path;
}

/// Druck aus der Strichgeschwindigkeit (für Finger und Maus), wie ihn
/// perfect_freehand selbst schätzen würde.
List<InkPoint> simulatePressure(List<InkPoint> points, double size) {
  if (points.isEmpty) return points;
  const rate = 0.275;
  double sim(int i, double prev) {
    if (i == 0) return prev;
    final a = points[i - 1], b = points[i];
    final d = math.sqrt(math.pow(b.x - a.x, 2) + math.pow(b.y - a.y, 2));
    final sp = math.min(1.0, d / size);
    final rp = math.min(1.0, 1.0 - sp);
    return math.min(1.0, prev + (rp - prev) * (sp * rate));
  }

  // Start wie in perfect_freehand: Mittel der ersten Punkte (kein dicker
  // Anfang).
  var prev = 0.5;
  for (var i = 0; i < math.min(10, points.length - 1); i++) {
    prev = (prev + sim(i, prev)) / 2;
  }
  return [
    for (var i = 0; i < points.length; i++)
      InkPoint(points[i].x, points[i].y, prev = sim(i, prev)),
  ];
}

/// Glättet den Druck vorwärts und rückwärts (ohne Versatz entlang des
/// Strichs); die Position der Punkte bleibt unverändert.
List<InkPoint> smoothPressure(List<InkPoint> points, {double amount = 0.35}) {
  if (points.length < 3) return points;
  final p = [for (final x in points) x.pressure];
  for (var i = 1; i < p.length; i++) {
    p[i] = p[i - 1] + (p[i] - p[i - 1]) * amount;
  }
  for (var i = p.length - 2; i >= 0; i--) {
    p[i] = p[i + 1] + (p[i] - p[i + 1]) * amount;
  }
  return [
    for (var i = 0; i < points.length; i++)
      InkPoint(points[i].x, points[i].y, p[i]),
  ];
}

/// Verdichtet die Eingabepunkte mit einer zentripetalen Catmull-Rom-Kurve.
///
/// Stift und Finger liefern nur so viele Punkte, wie Bilder pro Sekunde
/// gezeichnet werden; bei schnellen Strichen liegen sie mehrere Punkte
/// auseinander, und der Umriss wird eckig. Die Kurve geht exakt durch alle
/// gemessenen Punkte und füllt die Lücken weich auf (ohne Überschwingen),
/// der Druck wird linear übertragen.
List<PointVector> densifyPoints(
  List<InkPoint> points, {
  required bool hasPressure,
  double step = 1.0,
}) {
  PointVector pv(double x, double y, double p) =>
      PointVector(x, y, hasPressure ? p : null);
  if (points.length < 3) {
    return [for (final p in points) pv(p.x, p.y, p.pressure)];
  }
  final out = <PointVector>[];
  final n = points.length;
  for (var i = 0; i < n - 1; i++) {
    final p1 = points[i];
    final p2 = points[i + 1];
    out.add(pv(p1.x, p1.y, p1.pressure));
    final dx = p2.x - p1.x, dy = p2.y - p1.y;
    final d = math.sqrt(dx * dx + dy * dy);
    final steps = math.min(24, (d / step).floor());
    if (steps < 2) continue;
    // Nachbarpunkte (an den Enden gespiegelt)
    final p0 = i > 0
        ? points[i - 1]
        : InkPoint(2 * p1.x - p2.x, 2 * p1.y - p2.y, p1.pressure);
    final p3 = i + 2 < n
        ? points[i + 2]
        : InkPoint(2 * p2.x - p1.x, 2 * p2.y - p1.y, p2.pressure);
    double knot(InkPoint a, InkPoint b) {
      final ex = b.x - a.x, ey = b.y - a.y;
      return math.max(1e-4, math.pow(ex * ex + ey * ey, 0.25).toDouble());
    }

    const t0 = 0.0;
    final t1 = t0 + knot(p0, p1);
    final t2 = t1 + knot(p1, p2);
    final t3 = t2 + knot(p2, p3);
    for (var k = 1; k < steps; k++) {
      final t = t1 + (t2 - t1) * k / steps;
      double lerp(double a, double b, double ta, double tb) =>
          (tb - t) / (tb - ta) * a + (t - ta) / (tb - ta) * b;
      final a1x = lerp(p0.x, p1.x, t0, t1), a1y = lerp(p0.y, p1.y, t0, t1);
      final a2x = lerp(p1.x, p2.x, t1, t2), a2y = lerp(p1.y, p2.y, t1, t2);
      final a3x = lerp(p2.x, p3.x, t2, t3), a3y = lerp(p2.y, p3.y, t2, t3);
      final b1x = lerp(a1x, a2x, t0, t2), b1y = lerp(a1y, a2y, t0, t2);
      final b2x = lerp(a2x, a3x, t1, t3), b2y = lerp(a2y, a3y, t1, t3);
      final cx = lerp(b1x, b2x, t1, t2), cy = lerp(b1y, b2y, t1, t2);
      final f = k / steps;
      out.add(pv(cx, cy, p1.pressure + (p2.pressure - p1.pressure) * f));
    }
  }
  final last = points.last;
  out.add(pv(last.x, last.y, last.pressure));
  return out;
}

/// Formen: exakte Mittellinie, gezeichnet als Kontur (nicht gefüllt).
Path _polyline(Stroke s) {
  final path = Path();
  if (s.points.isEmpty) return path;
  path.moveTo(s.points.first.x, s.points.first.y);
  for (final p in s.points.skip(1)) {
    path.lineTo(p.x, p.y);
  }
  if (s.points.length == 1) {
    path.lineTo(s.points.first.x + 0.01, s.points.first.y);
  }
  return path;
}

void _setupPaint(Paint paint, Stroke s) {
  if (s.tool == InkTool.shape) {
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
  } else {
    paint.style = PaintingStyle.fill;
  }
}

/// Deckkraft, mit der eine Stiftart gezeichnet wird.
double strokeOpacity(Stroke s) => switch (s.tool) {
  InkTool.shape => 1,
  InkTool.highlighter => 1, // Ebene als Ganzes halbtransparent, s. paintStrokes
  InkTool.pen => s.penType == PenType.pencil ? 0.82 : 1,
};

const highlighterOpacity = 0.38;

/// Deckkraft eines Textmarker-Strichs: neuere Striche speichern sie im
/// Alphakanal der Farbe, ältere (deckend gespeichert) nutzen den Standard.
double highlightOpacityOf(Stroke s) {
  final a = (s.color >> 24) & 0xFF;
  return a >= 0xFF ? highlighterOpacity : (a / 255).clamp(0.1, 0.9);
}

/// Zeichnet Striche: zuerst alle Textmarker (je Deckkraft als eine
/// halbtransparente Ebene, damit Überlappungen nicht nachdunkeln), danach die
/// Tinte darüber.
void paintStrokes(Canvas canvas, Iterable<Stroke> strokes, {Rect? pageRect}) {
  final paint = Paint()..isAntiAlias = true;
  final groups = <double, List<Stroke>>{};
  for (final s in strokes) {
    if (s.tool == InkTool.highlighter) {
      (groups[highlightOpacityOf(s)] ??= []).add(s);
    }
  }
  for (final MapEntry(key: opacity, value: list) in groups.entries) {
    canvas.saveLayer(
      pageRect,
      Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
    );
    for (final s in list) {
      paint.color = Color(s.color | 0xFF000000);
      canvas.drawPath(s.path, paint);
    }
    canvas.restore();
  }
  for (final s in strokes) {
    if (s.tool == InkTool.highlighter) continue;
    paint.color = Color(s.color).withValues(alpha: strokeOpacity(s));
    _setupPaint(paint, s);
    canvas.drawPath(s.path, paint);
  }
}

/// Zeichnet einen noch nicht abgeschlossenen Strich.
void paintLiveStroke(Canvas canvas, Stroke s) {
  final path = buildStrokePath(s, complete: false);
  final paint = Paint()..isAntiAlias = true;
  if (s.tool == InkTool.highlighter) {
    paint.color = Color(s.color | 0xFF000000)
        .withValues(alpha: highlightOpacityOf(s));
  } else {
    paint.color = Color(s.color).withValues(alpha: strokeOpacity(s));
  }
  _setupPaint(paint, s);
  canvas.drawPath(path, paint);
}
