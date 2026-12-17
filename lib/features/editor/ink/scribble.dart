import 'dart:math' as math;
import 'dart:ui';

import 'stroke.dart';

/// Erkennt „Wegkritzeln“: ein Strich, der mehrmals schnell hin und her geht
/// (Zickzack), wie man etwas auf Papier durchstreicht.
///
/// Gezählt werden die Richtungswechsel entlang der Hauptrichtung des
/// Strichs. Nur volle Bewegungen zählen (mindestens ein Viertel der Breite),
/// damit gewöhnliche Buchstaben nicht als Kritzeln gelten.
bool isScribble(List<Offset> pts) {
  if (pts.length < 12) return false;
  var minX = pts.first.dx, maxX = minX, minY = pts.first.dy, maxY = minY;
  var length = 0.0;
  var cx = 0.0, cy = 0.0;
  for (var i = 0; i < pts.length; i++) {
    final p = pts[i];
    minX = math.min(minX, p.dx);
    maxX = math.max(maxX, p.dx);
    minY = math.min(minY, p.dy);
    maxY = math.max(maxY, p.dy);
    cx += p.dx;
    cy += p.dy;
    if (i > 0) length += (p - pts[i - 1]).distance;
  }
  final diag = Offset(maxX - minX, maxY - minY).distance;
  if (diag < 8 || length < diag * 2.6) return false;
  // Kritzeln ist eine zusammenhängende Bewegung: große Sprünge zwischen zwei
  // Punkten (z. B. ein verlorenes „Stift abgehoben“) schließen es aus.
  for (var i = 1; i < pts.length; i++) {
    if ((pts[i] - pts[i - 1]).distance > math.max(12.0, diag * 0.45)) {
      return false;
    }
  }

  // Hauptrichtung (Hauptachse der Punktwolke)
  cx /= pts.length;
  cy /= pts.length;
  var sxx = 0.0, syy = 0.0, sxy = 0.0;
  for (final p in pts) {
    final dx = p.dx - cx, dy = p.dy - cy;
    sxx += dx * dx;
    syy += dy * dy;
    sxy += dx * dy;
  }
  final angle = 0.5 * math.atan2(2 * sxy, sxx - syy);
  final ax = math.cos(angle), ay = math.sin(angle);
  final proj = [for (final p in pts) p.dx * ax + p.dy * ay];
  final extent = proj.reduce(math.max) - proj.reduce(math.min);
  if (extent < 8) return false;

  // Richtungswechsel mit Hysterese
  final h = extent * 0.25;
  var reversals = 0;
  var dir = 0;
  var ref = proj.first;
  for (final v in proj.skip(1)) {
    if (dir == 0) {
      if ((v - ref).abs() > h) {
        dir = v > ref ? 1 : -1;
        ref = v;
      }
    } else if (dir == 1) {
      if (v > ref) {
        ref = v;
      } else if (ref - v > h) {
        reversals++;
        dir = -1;
        ref = v;
      }
    } else {
      if (v < ref) {
        ref = v;
      } else if (v - ref > h) {
        reversals++;
        dir = 1;
        ref = v;
      }
    }
  }
  return reversals >= 4;
}

/// Striche, die das Kritzeln [scribble] überdeckt: mindestens die Hälfte
/// ihrer Punkte liegt im Bereich des Kritzelns.
List<Stroke> strokesUnderScribble(Stroke scribble, Iterable<Stroke> strokes) {
  final area = scribble.bounds.inflate(scribble.width);
  final hits = <Stroke>[];
  for (final s in strokes) {
    if (identical(s, scribble) || !area.overlaps(s.bounds)) continue;
    if (s.points.isEmpty) continue;
    var inside = 0;
    for (final p in s.points) {
      if (area.contains(p.offset)) inside++;
    }
    if (inside >= s.points.length * 0.5) hits.add(s);
  }
  return hits;
}
