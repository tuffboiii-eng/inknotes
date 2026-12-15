import 'dart:math' as math;
import 'dart:ui';

import 'package:perfect_freehand/perfect_freehand.dart';

import 'stroke.dart';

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
        smoothing: 0.5,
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
          thinning: 0.18,
          smoothing: 0.55,
          streamline: 0.45,
          simulatePressure: simulate,
          isComplete: complete,
        ),
        PenType.fountain => StrokeOptions(
          size: s.width * 1.25,
          thinning: 0.62,
          smoothing: 0.6,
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
          thinning: 0.4,
          smoothing: 0.45,
          streamline: 0.35,
          simulatePressure: simulate,
          isComplete: complete,
        ),
        PenType.brush => StrokeOptions(
          size: s.width * 2.4,
          thinning: 0.82,
          smoothing: 0.7,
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
  final input = [
    for (final p in s.points)
      PointVector(p.x, p.y, s.hasPressure ? p.pressure : null),
  ];
  final outline = getStroke(
    input,
    options: strokeOptions(s, complete: complete),
  );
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
