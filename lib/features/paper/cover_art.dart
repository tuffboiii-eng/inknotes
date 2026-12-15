import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../models/enums.dart';

/// Zeichnet ein Notizbuch-Cover (Muster, Buchrücken, Gummiband) in [size].
/// Wird für die Bibliothek, die Titelseite im Editor und den Export genutzt.
void paintCoverArt(
  Canvas canvas,
  Size size,
  CoverPattern pattern,
  Color color,
) {
  const black = Color(0xFF000000);
  const white = Color(0xFFFFFFFF);
  final rect = Offset.zero & size;
  final hsl = HSLColor.fromColor(color);
  final light = hsl.withLightness((hsl.lightness + 0.08).clamp(0, 1)).toColor();
  final dark = hsl.withLightness((hsl.lightness - 0.10).clamp(0, 1)).toColor();

  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [light, color, dark],
        stops: const [0, 0.55, 1],
      ).createShader(rect),
  );

  final ink = Paint()
    ..color = white.withValues(alpha: 0.13)
    ..strokeWidth = math.max(1, size.width / 120)
    ..style = PaintingStyle.stroke;
  final w = size.width;
  final h = size.height;

  switch (pattern) {
    case CoverPattern.plain:
      break;
    case CoverPattern.linen:
      final p = Paint()
        ..color = black.withValues(alpha: 0.05)
        ..strokeWidth = 0.6;
      for (var y = 0.0; y < h; y += 2.2) {
        canvas.drawLine(Offset(0, y), Offset(w, y), p);
      }
      for (var x = 0.0; x < w; x += 2.2) {
        canvas.drawLine(Offset(x, 0), Offset(x, h), p);
      }
    case CoverPattern.stripes:
      final s = w / 9;
      ink.strokeWidth = s * 0.35;
      for (var x = -h; x < w + h; x += s) {
        canvas.drawLine(Offset(x, h), Offset(x + h, 0), ink);
      }
    case CoverPattern.dots:
      final s = w / 10;
      final dot = Paint()..color = white.withValues(alpha: 0.18);
      var row = 0;
      for (var y = s / 2; y < h; y += s, row++) {
        for (var x = (row.isEven ? s / 2 : s); x < w; x += s) {
          canvas.drawCircle(Offset(x, y), s * 0.14, dot);
        }
      }
    case CoverPattern.waves:
      final s = h / 12;
      for (var y = 0.0; y < h + s; y += s) {
        final path = Path()..moveTo(0, y);
        for (var x = 0.0; x <= w; x += w / 4) {
          path.quadraticBezierTo(x + w / 8, y - s * 0.45, x + w / 4, y);
        }
        canvas.drawPath(path, ink);
      }
    case CoverPattern.grid:
      final s = w / 8;
      for (var x = s; x < w; x += s) {
        canvas.drawLine(Offset(x, 0), Offset(x, h), ink);
      }
      for (var y = s; y < h; y += s) {
        canvas.drawLine(Offset(0, y), Offset(w, y), ink);
      }
  }

  // Buchrücken.
  final spineW = w * 0.075;
  final spine = Rect.fromLTWH(0, 0, spineW, h);
  canvas.drawRect(
    spine,
    Paint()
      ..shader = LinearGradient(
        colors: [
          black.withValues(alpha: 0.28),
          black.withValues(alpha: 0.08),
          white.withValues(alpha: 0.10),
        ],
        stops: const [0, 0.7, 1],
      ).createShader(spine),
  );
  canvas.drawLine(
    Offset(spineW, 0),
    Offset(spineW, h),
    Paint()
      ..color = black.withValues(alpha: 0.18)
      ..strokeWidth = 1,
  );

  // Gummiband.
  final bandX = w * 0.86;
  final band = Rect.fromLTWH(bandX, 0, w * 0.035, h);
  canvas.drawRect(
    band,
    Paint()
      ..shader = LinearGradient(
        colors: [
          black.withValues(alpha: 0.35),
          black.withValues(alpha: 0.22),
          black.withValues(alpha: 0.38),
        ],
      ).createShader(band),
  );
}
