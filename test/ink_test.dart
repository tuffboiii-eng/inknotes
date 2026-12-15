import 'package:flutter_test/flutter_test.dart';
import 'package:inknotes/features/editor/ink/eraser.dart';
import 'package:inknotes/features/editor/ink/stroke.dart';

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
}
