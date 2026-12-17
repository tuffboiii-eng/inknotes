import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../cv/quad.dart';

/// Farben und Maße des Scanners.
abstract final class ScanColors {
  static const background = Color(0xFF0B0B0E);
  static const surface = Color(0xFF1B1C21);
  static const surfaceHigh = Color(0xFF2A2B31);
  static const blue = Color(0xFF3D8BFF);
  static const blueBright = Color(0xFF6AA8FF);
  static const text = Color(0xFFF4F4F6);
  static const textMuted = Color(0xFFA2A4AD);
}

/// Bildrechteck, wenn ein Bild der Größe [image] mit „contain“ in [box]
/// gezeigt wird.
Rect containRect(Size image, Size box) {
  if (image.isEmpty || box.isEmpty) return Offset.zero & box;
  final s = math.min(box.width / image.width, box.height / image.height);
  final w = image.width * s, h = image.height * s;
  return Rect.fromLTWH((box.width - w) / 2, (box.height - h) / 2, w, h);
}

/// Pfad durch die vier Ecken mit leicht abgerundeten Ecken.
Path roundedQuadPath(List<Offset> pts, double radius) {
  final path = Path();
  for (var i = 0; i < 4; i++) {
    final p = pts[i];
    final prev = pts[(i + 3) % 4], next = pts[(i + 1) % 4];
    final toPrev = prev - p, toNext = next - p;
    final r = math.min(radius, math.min(toPrev.distance, toNext.distance) / 3);
    final a = p + toPrev / toPrev.distance * r;
    final b = p + toNext / toNext.distance * r;
    if (i == 0) {
      path.moveTo(a.dx, a.dy);
    } else {
      path.lineTo(a.dx, a.dy);
    }
    path.quadraticBezierTo(p.dx, p.dy, b.dx, b.dy);
  }
  path.close();
  return path;
}

/// Blauer Erkennungsrahmen entlang der gefundenen Blattkanten.
class DetectionFramePainter extends CustomPainter {
  DetectionFramePainter({
    required this.quad,
    required this.opacity,
    required this.ready,
    required this.pulse,
    super.repaint,
  });

  /// Ecken in Bildschirmkoordinaten.
  final Quad? quad;
  final double opacity;

  /// 0…1: wie „aufnahmebereit“ (ruhig, scharf, hell genug).
  final double ready;

  /// 0…1, läuft im Kreis (leichtes Pulsieren).
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final q = quad;
    if (q == null || opacity <= 0.01) return;
    final pts = q.points;
    final path = roundedQuadPath(pts, 14);
    final color = Color.lerp(ScanColors.blue, ScanColors.blueBright, ready)!;
    final breathe = 0.5 + 0.5 * math.sin(pulse * 2 * math.pi);
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(
          alpha: opacity * (0.14 + 0.10 * ready + 0.04 * breathe),
        ),
    );
    // Weicher Schein, dann klare Linie.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9 + 3 * ready
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: opacity * 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 + 1.5 * ready
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: opacity),
    );
    // Eckmarken.
    for (final p in pts) {
      final r = 7.5 + 1.5 * ready + 1.2 * breathe;
      canvas.drawCircle(
        p,
        r + 2.5,
        Paint()..color = color.withValues(alpha: opacity),
      );
      canvas.drawCircle(
        p,
        r - 1,
        Paint()..color = Colors.white.withValues(alpha: opacity),
      );
    }
  }

  @override
  bool shouldRepaint(DetectionFramePainter old) => true;
}

/// Runder, halbdurchsichtiger Knopf für die Kameraleiste.
class ScanRoundButton extends StatelessWidget {
  const ScanRoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.size = 44,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? const Color(0xF2FFFFFF) : const Color(0x66000000),
              border: Border.all(color: const Color(0x33FFFFFF)),
            ),
            child: Icon(
              icon,
              size: size * 0.45,
              color: onTap == null
                  ? const Color(0x66FFFFFF)
                  : active
                  ? const Color(0xFF111111)
                  : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

/// Zeichnet ein [ui.Image] in [rect].
void paintScanImage(Canvas canvas, ui.Image img, Rect rect) {
  canvas.drawImageRect(
    img,
    Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
    rect,
    Paint()..filterQuality = FilterQuality.medium,
  );
}
