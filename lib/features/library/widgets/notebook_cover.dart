import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../models/enums.dart';

/// Ein prozedural gezeichnetes Notizbuch-Cover mit Buchrücken, Gummiband
/// und Musterung – komplett eigene Gestaltung.
class NotebookCover extends StatelessWidget {
  const NotebookCover({
    super.key,
    required this.pattern,
    required this.color,
    this.title,
    this.elevation = 1,
  });

  final CoverPattern pattern;
  final Color color;
  final String? title;
  final double elevation;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 0.77,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(4),
            bottomLeft: Radius.circular(4),
            topRight: Radius.circular(10),
            bottomRight: Radius.circular(10),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.10 * elevation),
              blurRadius: 6 * elevation,
              offset: Offset(0, 2 * elevation),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06 * elevation),
              blurRadius: 18 * elevation,
              offset: Offset(0, 8 * elevation),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(4),
            bottomLeft: Radius.circular(4),
            topRight: Radius.circular(10),
            bottomRight: Radius.circular(10),
          ),
          child: CustomPaint(
            painter: _CoverPainter(pattern, color),
            child: title == null
                ? null
                : Align(
                    alignment: const Alignment(0.1, -0.45),
                    child: FractionallySizedBox(
                      widthFactor: 0.66,
                      child: _TitleLabel(title: title!),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _TitleLabel extends StatelessWidget {
  const _TitleLabel({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final fontSize = (c.maxWidth / 9).clamp(7.0, 18.0);
        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: fontSize * 0.6,
            vertical: fontSize * 0.5,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFFDFBF6),
            borderRadius: BorderRadius.circular(fontSize * 0.35),
          ),
          child: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: fontSize,
              height: 1.15,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF2B2B2B),
            ),
          ),
        );
      },
    );
  }
}

class _CoverPainter extends CustomPainter {
  _CoverPainter(this.pattern, this.color);
  final CoverPattern pattern;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final hsl = HSLColor.fromColor(color);
    final light = hsl
        .withLightness((hsl.lightness + 0.08).clamp(0, 1))
        .toColor();
    final dark = hsl
        .withLightness((hsl.lightness - 0.10).clamp(0, 1))
        .toColor();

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
      ..color = Colors.white.withValues(alpha: 0.13)
      ..strokeWidth = math.max(1, size.width / 120)
      ..style = PaintingStyle.stroke;
    final w = size.width;
    final h = size.height;

    switch (pattern) {
      case CoverPattern.plain:
        break;
      case CoverPattern.linen:
        final p = Paint()
          ..color = Colors.black.withValues(alpha: 0.05)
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
        final dot = Paint()..color = Colors.white.withValues(alpha: 0.18);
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
            Colors.black.withValues(alpha: 0.28),
            Colors.black.withValues(alpha: 0.08),
            Colors.white.withValues(alpha: 0.10),
          ],
          stops: const [0, 0.7, 1],
        ).createShader(spine),
    );
    canvas.drawLine(
      Offset(spineW, 0),
      Offset(spineW, h),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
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
            Colors.black.withValues(alpha: 0.35),
            Colors.black.withValues(alpha: 0.22),
            Colors.black.withValues(alpha: 0.38),
          ],
        ).createShader(band),
    );
  }

  @override
  bool shouldRepaint(_CoverPainter old) =>
      old.pattern != pattern || old.color != color;
}

/// Ordner-Symbol im Stil einer Mappe.
class FolderArt extends StatelessWidget {
  const FolderArt({super.key, required this.color, this.highlighted = false});
  final Color color;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 0.77,
      child: Center(
        child: AspectRatio(
          aspectRatio: 1.25,
          child: AnimatedScale(
            scale: highlighted ? 1.08 : 1,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutBack,
            child: CustomPaint(painter: _FolderPainter(color, highlighted)),
          ),
        ),
      ),
    );
  }
}

class _FolderPainter extends CustomPainter {
  _FolderPainter(this.color, this.highlighted);
  final Color color;
  final bool highlighted;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = w * 0.06;
    final hsl = HSLColor.fromColor(color);
    final back = hsl
        .withLightness((hsl.lightness - 0.08).clamp(0, 1))
        .toColor();
    final front = hsl
        .withLightness((hsl.lightness + 0.06).clamp(0, 1))
        .toColor();

    final tab = Path()
      ..moveTo(0, h * 0.12 + r)
      ..quadraticBezierTo(0, h * 0.12, r, h * 0.12)
      ..lineTo(w * 0.34, h * 0.12)
      ..lineTo(w * 0.42, h * 0.22)
      ..lineTo(w - r, h * 0.22)
      ..quadraticBezierTo(w, h * 0.22, w, h * 0.22 + r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..close();
    canvas.drawShadow(tab, Colors.black, 3, false);
    canvas.drawPath(tab, Paint()..color = back);

    // Papierkante.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.06, h * 0.26, w * 0.88, h * 0.4),
        Radius.circular(r * 0.6),
      ),
      Paint()..color = const Color(0xFFFBFBF8),
    );

    final frontRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, h * 0.34, w, h * 0.66),
      Radius.circular(r),
    );
    canvas.drawRRect(
      frontRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [front, color],
        ).createShader(frontRect.outerRect),
    );
    if (highlighted) {
      canvas.drawRRect(
        frontRect.inflate(2),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.9)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(_FolderPainter old) =>
      old.color != color || old.highlighted != highlighted;
}
