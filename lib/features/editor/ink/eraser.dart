import 'dart:ui';

import 'stroke.dart';

double _distToSegmentSq(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final len = ab.distanceSquared;
  if (len == 0) return (p - a).distanceSquared;
  var t = ((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / len;
  t = t.clamp(0.0, 1.0);
  final proj = Offset(a.dx + ab.dx * t, a.dy + ab.dy * t);
  return (p - proj).distanceSquared;
}

/// True, wenn der Radierer (Kreis) den Strich berührt.
bool strokeHitByCircle(Stroke s, Offset center, double radius) {
  final r = radius + s.width / 2;
  if (!s.bounds.inflate(radius).contains(center)) return false;
  final r2 = r * r;
  final pts = s.points;
  if (pts.length == 1) return (pts.first.offset - center).distanceSquared <= r2;
  for (var i = 0; i < pts.length - 1; i++) {
    if (_distToSegmentSq(center, pts[i].offset, pts[i + 1].offset) <= r2) {
      return true;
    }
  }
  return false;
}

/// Strich-Radierer: entfernt ganze Striche, die berührt werden.
/// Liefert `null`, wenn sich nichts geändert hat.
List<Stroke>? eraseWholeStrokes(
  List<Stroke> strokes,
  Offset from,
  Offset to,
  double radius,
) {
  var changed = false;
  final result = <Stroke>[];
  for (final s in strokes) {
    if (_hitAlong(s, from, to, radius)) {
      changed = true;
    } else {
      result.add(s);
    }
  }
  return changed ? result : null;
}

bool _hitAlong(Stroke s, Offset from, Offset to, double radius) {
  // Bewegung des Radierers in kleinen Schritten prüfen, damit schnelle
  // Bewegungen keine Striche überspringen.
  final dist = (to - from).distance;
  final steps = (dist / (radius * 0.5)).ceil().clamp(1, 64);
  for (var i = 0; i <= steps; i++) {
    final c = Offset.lerp(from, to, i / steps)!;
    if (strokeHitByCircle(s, c, radius)) return true;
  }
  return false;
}

/// Bereichs-Radierer: entfernt nur die berührten Teile und teilt Striche.
List<Stroke>? erasePartial(
  List<Stroke> strokes,
  Offset from,
  Offset to,
  double radius,
) {
  var changed = false;
  final result = <Stroke>[];
  final dist = (to - from).distance;
  final steps = (dist / (radius * 0.5)).ceil().clamp(1, 64);
  final centers = [
    for (var i = 0; i <= steps; i++) Offset.lerp(from, to, i / steps)!,
  ];

  for (final s in strokes) {
    if (!centers.any((c) => s.bounds.inflate(radius).contains(c))) {
      result.add(s);
      continue;
    }
    // Nur was der Radierer wirklich berührt: Kreis plus halbe Strichbreite.
    final r = radius + s.width * 0.5;
    final r2 = r * r;
    bool inside(InkPoint p) =>
        centers.any((c) => (p.offset - c).distanceSquared <= r2);

    // Punkte verdichten, damit auch lange gerade Segmente sauber getrennt werden.
    // Feine Abstände, damit die Lücke nicht größer wird als der Radierer.
    final dense = _densify(s.points, (radius * 0.2).clamp(0.4, 1.5));
    final orig = Set<InkPoint>.identity()..addAll(s.points);
    final pieces = <List<InkPoint>>[];
    var current = <InkPoint>[];
    var removedAny = false;
    // Nur Originalpunkte und die neuen Schnittkanten behalten.
    void flush() {
      if (current.isEmpty) return;
      pieces.add([
        for (var i = 0; i < current.length; i++)
          if (i == 0 || i == current.length - 1 || orig.contains(current[i]))
            current[i],
      ]);
      current = <InkPoint>[];
    }

    for (final p in dense) {
      if (inside(p)) {
        removedAny = true;
        flush();
      } else {
        current.add(p);
      }
    }
    flush();
    if (!removedAny) {
      result.add(s);
      continue;
    }
    changed = true;
    for (final piece in pieces) {
      result.add(s.withPoints(piece));
    }
  }
  return changed ? result : null;
}

List<InkPoint> _densify(List<InkPoint> pts, double maxGap) {
  if (pts.length < 2) return pts;
  final out = <InkPoint>[pts.first];
  for (var i = 1; i < pts.length; i++) {
    final a = pts[i - 1], b = pts[i];
    final d = (b.offset - a.offset).distance;
    if (d > maxGap) {
      final n = (d / maxGap).ceil();
      for (var k = 1; k < n; k++) {
        final t = k / n;
        out.add(
          InkPoint(
            a.x + (b.x - a.x) * t,
            a.y + (b.y - a.y) * t,
            a.pressure + (b.pressure - a.pressure) * t,
          ),
        );
      }
    }
    out.add(b);
  }
  return out;
}
