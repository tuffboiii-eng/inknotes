import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../ink/stroke.dart';

/// Eigene Stiftsymbole: jede Stiftart hat eine erkennbare Spitze
/// (Feder, Kugel, Holz mit Mine, Borsten, Keilspitze). Die Spitze zeigt die
/// aktuelle Tintenfarbe, der Umriss nimmt die Symbolfarbe.
enum PenGlyphKind { fountain, ballpoint, pencil, brush, marker }

PenGlyphKind penGlyphOf(PenType p) => switch (p) {
  PenType.fountain => PenGlyphKind.fountain,
  PenType.ballpoint => PenGlyphKind.ballpoint,
  PenType.pencil => PenGlyphKind.pencil,
  PenType.brush => PenGlyphKind.brush,
};

class PenGlyph extends StatelessWidget {
  const PenGlyph(this.kind, {super.key, this.ink, this.size, this.color});

  final PenGlyphKind kind;

  /// Farbe der Spitze (null = Symbolfarbe).
  final Color? ink;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    final fg = color ?? theme.color ?? Colors.white;
    return SizedBox(
      width: s,
      height: s,
      child: CustomPaint(painter: _PenGlyphPainter(kind, fg, ink ?? fg)),
    );
  }
}

class _PenGlyphPainter extends CustomPainter {
  _PenGlyphPainter(this.kind, this.fg, this.ink);
  final PenGlyphKind kind;
  final Color fg;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.shortestSide / 24;
    canvas
      ..save()
      ..scale(k)
      ..translate(12, 12)
      // Spitze nach links unten, wie beim Schreiben
      ..rotate(-math.pi / 4);
    final line = Paint()
      ..color = fg
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = ink;
    final solid = Paint()..color = fg;

    RRect body(double l, double r, double h, [double rad = 1.6]) =>
        RRect.fromLTRBR(l, -h, r, h, Radius.circular(rad));

    switch (kind) {
      case PenGlyphKind.ballpoint:
        canvas.drawRRect(body(-4, 13.5, 2.4), line);
        canvas.drawLine(const Offset(8, -2.4), const Offset(8, 2.4), line);
        final cone = Path()
          ..moveTo(-4, -2.4)
          ..lineTo(-10.5, -0.8)
          ..lineTo(-10.5, 0.8)
          ..lineTo(-4, 2.4)
          ..close();
        canvas.drawPath(cone, line);
        canvas.drawCircle(const Offset(-12, 0), 1.3, fill);
      case PenGlyphKind.fountain:
        canvas.drawRRect(body(-1, 13.5, 3.1, 2.2), line);
        canvas.drawLine(const Offset(2, -3.1), const Offset(2, 3.1), line);
        final nib = Path()
          ..moveTo(-1, -3.1)
          ..quadraticBezierTo(-7, -2.6, -13, 0)
          ..quadraticBezierTo(-7, 2.6, -1, 3.1)
          ..close();
        canvas.drawPath(nib, fill);
        canvas.drawPath(nib, line);
        canvas.drawLine(
          const Offset(-12, 0),
          const Offset(-5.5, 0),
          line..strokeWidth = 1,
        );
        line.strokeWidth = 1.5;
        canvas.drawCircle(const Offset(-5, 0), 1, solid);
      case PenGlyphKind.pencil:
        canvas.drawRect(const Rect.fromLTRB(-4, -3, 11, 3), line);
        canvas.drawLine(const Offset(-4, 0), const Offset(11, 0), line);
        // Radiergummi am Ende
        canvas.drawRRect(
          RRect.fromLTRBR(11, -3, 14, 3, const Radius.circular(1.4)),
          solid,
        );
        final wood = Path()
          ..moveTo(-4, -3)
          ..lineTo(-10, -1.1)
          ..lineTo(-10, 1.1)
          ..lineTo(-4, 3)
          ..close();
        canvas.drawPath(wood, line);
        final lead = Path()
          ..moveTo(-10, -1.4)
          ..lineTo(-13.5, 0)
          ..lineTo(-10, 1.4)
          ..close();
        canvas.drawPath(lead, fill);
      case PenGlyphKind.brush:
        final handle = Path()
          ..moveTo(0, -1.8)
          ..lineTo(14, -1.1)
          ..lineTo(14, 1.1)
          ..lineTo(0, 1.8)
          ..close();
        canvas.drawPath(handle, line);
        canvas.drawRect(const Rect.fromLTRB(-4, -2.4, 0, 2.4), solid);
        final bristles = Path()
          ..moveTo(-4, -2.4)
          ..quadraticBezierTo(-9.5, -3.6, -14, 0)
          ..quadraticBezierTo(-9.5, 3.6, -4, 2.4)
          ..close();
        canvas.drawPath(bristles, fill);
        canvas.drawPath(bristles, line);
      case PenGlyphKind.marker:
        canvas.drawRRect(body(-3, 13.5, 4, 2.4), line);
        canvas.drawLine(const Offset(5, -4), const Offset(5, 4), line);
        canvas.drawRect(const Rect.fromLTRB(-6.5, -3, -3, 3), line);
        final chisel = Path()
          ..moveTo(-6.5, -2.6)
          ..lineTo(-12.5, -2.6)
          ..lineTo(-9.5, 2.6)
          ..lineTo(-6.5, 2.6)
          ..close();
        canvas.drawPath(chisel, fill);
        canvas.drawPath(chisel, line..strokeWidth = 1.2);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PenGlyphPainter old) =>
      old.kind != kind || old.fg != fg || old.ink != ink;
}
