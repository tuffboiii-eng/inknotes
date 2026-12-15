import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../ink/stroke.dart';

/// Gezeichnete Werkzeug-Symbole (eigenes Design): Stifte stehen senkrecht,
/// die Spitze trägt die aktuelle Farbe.
enum ToolGlyph { fountain, ballpoint, pencil, brush, highlighter, eraser }

ToolGlyph glyphForPen(PenType t) => switch (t) {
  PenType.fountain => ToolGlyph.fountain,
  PenType.ballpoint => ToolGlyph.ballpoint,
  PenType.pencil => ToolGlyph.pencil,
  PenType.brush => ToolGlyph.brush,
};

class ToolGlyphIcon extends StatelessWidget {
  const ToolGlyphIcon({
    super.key,
    required this.glyph,
    required this.tint,
    required this.body,
    this.size = 26,
  });

  final ToolGlyph glyph;
  final Color tint;
  final Color body;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(size * 0.62, size),
    painter: _GlyphPainter(glyph, tint, body),
  );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.tint, this.body);
  final ToolGlyph glyph;
  final Color tint;
  final Color body;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final bodyW = w * 0.62;
    final outline = Paint()
      ..color = body
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, w * 0.08)
      ..strokeJoin = StrokeJoin.round;
    final fillTint = Paint()..color = tint;

    switch (glyph) {
      case ToolGlyph.eraser:
        final r = RRect.fromRectAndRadius(
          Rect.fromLTWH(cx - bodyW / 2, h * 0.12, bodyW, h * 0.8),
          Radius.circular(bodyW * 0.3),
        );
        canvas.drawRRect(r, outline);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(cx - bodyW / 2, h * 0.62, bodyW, h * 0.3),
            bottomLeft: Radius.circular(bodyW * 0.3),
            bottomRight: Radius.circular(bodyW * 0.3),
          ),
          Paint()..color = tint,
        );
        return;
      case ToolGlyph.highlighter:
        final top = h * 0.36;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(cx - bodyW / 2, top, bodyW, h - top),
            Radius.circular(bodyW * 0.15),
          ),
          outline,
        );
        final tip = Path()
          ..moveTo(cx - bodyW / 2, top)
          ..lineTo(cx - bodyW * 0.3, h * 0.1)
          ..lineTo(cx + bodyW * 0.3, h * 0.04)
          ..lineTo(cx + bodyW / 2, top)
          ..close();
        canvas.drawPath(tip, fillTint);
        canvas.drawPath(tip, outline);
        return;
      case ToolGlyph.fountain:
      case ToolGlyph.ballpoint:
      case ToolGlyph.pencil:
      case ToolGlyph.brush:
        final top = h * 0.34;
        final bodyRect = Rect.fromLTWH(cx - bodyW / 2, top, bodyW, h - top);
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            bodyRect,
            topLeft: const Radius.circular(1.5),
            topRight: const Radius.circular(1.5),
          ),
          outline,
        );
        // Farbband am Schaft
        canvas.drawRect(
          Rect.fromLTWH(bodyRect.left, top + h * 0.1, bodyW, h * 0.1),
          fillTint,
        );
        final tip = Path();
        switch (glyph) {
          case ToolGlyph.fountain:
            tip
              ..moveTo(cx - bodyW / 2, top)
              ..quadraticBezierTo(cx - bodyW / 2, h * 0.14, cx, h * 0.02)
              ..quadraticBezierTo(cx + bodyW / 2, h * 0.14, cx + bodyW / 2, top)
              ..close();
          case ToolGlyph.ballpoint:
            tip
              ..moveTo(cx - bodyW / 2, top)
              ..lineTo(cx - bodyW * 0.12, h * 0.06)
              ..lineTo(cx + bodyW * 0.12, h * 0.06)
              ..lineTo(cx + bodyW / 2, top)
              ..close();
          case ToolGlyph.pencil:
            tip
              ..moveTo(cx - bodyW / 2, top)
              ..lineTo(cx, h * 0.02)
              ..lineTo(cx + bodyW / 2, top)
              ..close();
          default:
            tip
              ..moveTo(cx - bodyW / 2, top)
              ..cubicTo(
                cx - bodyW * 0.6,
                h * 0.2,
                cx - bodyW * 0.1,
                h * 0.08,
                cx,
                0,
              )
              ..cubicTo(
                cx + bodyW * 0.1,
                h * 0.08,
                cx + bodyW * 0.6,
                h * 0.2,
                cx + bodyW / 2,
                top,
              )
              ..close();
        }
        canvas.drawPath(tip, Paint()..color = body.withValues(alpha: 0.12));
        canvas.drawPath(tip, outline);
        // Spitze in Tintenfarbe
        final tipH = glyph == ToolGlyph.brush ? h * 0.16 : h * 0.1;
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(0, 0, w, tipH));
        canvas.drawPath(tip, fillTint);
        canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.tint != tint || old.body != body;
}
