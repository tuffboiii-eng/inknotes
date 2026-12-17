import 'package:flutter_test/flutter_test.dart';
import 'package:inknotes/features/editor/ink/eraser.dart';
import 'package:inknotes/features/editor/ink/stroke.dart';
import 'package:inknotes/features/editor/ink/stroke_renderer.dart';

Stroke line(double y, {InkTool tool = InkTool.pen}) => Stroke(
  tool: tool,
  penType: PenType.fountain,
  color: 0xFF1F5FD9,
  width: 2,
  points: [for (var x = 0.0; x <= 100; x += 5) InkPoint(x, y, 0.5 + x / 400)],
  hasPressure: true,
);

void main() {
  test('Striche werden verlustfrei gespeichert', () {
    final strokes = [line(10), line(50, tool: InkTool.highlighter)];
    final decoded = decodeStrokes(encodeStrokes(strokes));
    expect(decoded.length, 2);
    expect(decoded[1].tool, InkTool.highlighter);
    expect(decoded[0].penType, PenType.fountain);
    expect(decoded[0].color, 0xFF1F5FD9);
    expect(decoded[0].points.length, strokes[0].points.length);
    expect(decoded[0].points.last.x, closeTo(100, 1e-4));
    expect(decoded[0].points.last.pressure, closeTo(0.75, 1e-4));
    expect(decodeStrokes(null), isEmpty);
  });

  test('Radierer: ganze Striche', () {
    final strokes = [line(10), line(50)];
    final r = eraseWholeStrokes(
      strokes,
      const Offset(40, 0),
      const Offset(40, 20),
      4,
    );
    expect(r, isNotNull);
    expect(r!.length, 1);
    expect(
      eraseWholeStrokes(strokes, const Offset(40, 80), const Offset(40, 90), 4),
      isNull,
    );
  });

  test('Radierer: Bereich teilt den Strich', () {
    final r = erasePartial(
      [line(10)],
      const Offset(50, 0),
      const Offset(50, 20),
      6,
    );
    expect(r, isNotNull);
    expect(r!.length, 2);
    expect(r.every((s) => s.points.every((p) => (p.x - 50).abs() > 5)), isTrue);
  });

  test('Radierer: Bereich entfernt nur die berührte Stelle', () {
    // Lange gerade Linie mit nur zwei Punkten.
    final s = Stroke(
      tool: InkTool.pen,
      penType: PenType.fountain,
      color: 0xFF000000,
      width: 2,
      points: const [InkPoint(0, 10, 0.5), InkPoint(200, 10, 0.5)],
      hasPressure: false,
    );
    final r = erasePartial([s], const Offset(100, 0), const Offset(100, 20), 4);
    expect(r, isNotNull);
    expect(r!.length, 2);
    final left = r.first.points.last.x, right = r.last.points.first.x;
    // Lücke ≈ Radierer + Strichbreite, nicht mehr.
    expect(left, greaterThan(100 - 4 - 1 - 2));
    expect(right, lessThan(100 + 4 + 1 + 2));
    // Keine aufgeblähten Punktlisten: Original- plus Schnittpunkte.
    expect(r.first.points.length, lessThanOrEqualTo(2));
    expect(r.last.points.length, lessThanOrEqualTo(2));
  });

  test('Aufdrücken: mehr Druck gibt einen dickeren Strich', () {
    double thickness(double pressure) {
      final s = Stroke(
        tool: InkTool.pen,
        penType: PenType.fountain,
        color: 0xFF000000,
        width: 3,
        points: [
          for (var x = 0.0; x <= 200; x += 4)
            InkPoint(x, 50, pencilPressureCurve(pressure)),
        ],
        hasPressure: true,
      );
      // Breite in der Mitte des Strichs.
      final path = buildStrokePath(s, complete: true);
      var top = 50.0;
      for (var y = 50.0; y > 30; y -= 0.05) {
        if (!path.contains(Offset(100, y))) break;
        top = y;
      }
      return (50 - top) * 2;
    }

    final light = thickness(0.08), normal = thickness(0.25);
    final hard = thickness(0.9);
    expect(normal, greaterThan(light * 1.2));
    expect(hard, greaterThan(normal * 1.2));
    // Normaler Schreibdruck landet in der Mitte der Kennlinie.
    expect(pencilPressureCurve(0.25), closeTo(0.5, 0.01));
  });


}
