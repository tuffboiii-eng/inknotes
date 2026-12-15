import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Kategorien der eingebauten Sticker.
enum StickerCategory { marks, faces, notes, deco }

/// Ein eingebauter Sticker (eigene Vektorgrafik, im Code gezeichnet).
class StickerDef {
  const StickerDef(this.id, this.category, {this.aspect = 1});
  final String id;
  final StickerCategory category;

  /// Breite / Höhe.
  final double aspect;
}

const kStickers = <StickerDef>[
  // Markierungen
  StickerDef('star', StickerCategory.marks),
  StickerDef('heart', StickerCategory.marks),
  StickerDef('check', StickerCategory.marks),
  StickerDef('cross', StickerCategory.marks),
  StickerDef('warning', StickerCategory.marks),
  StickerDef('question', StickerCategory.marks),
  StickerDef('flag', StickerCategory.marks),
  StickerDef('pin', StickerCategory.marks),
  StickerDef('arrow', StickerCategory.marks, aspect: 1.6),
  StickerDef('num1', StickerCategory.marks),
  StickerDef('num2', StickerCategory.marks),
  StickerDef('num3', StickerCategory.marks),
  StickerDef('todo', StickerCategory.marks, aspect: 2.2),
  StickerDef('ok', StickerCategory.marks, aspect: 1.6),
  // Gesichter
  StickerDef('smile', StickerCategory.faces),
  StickerDef('laugh', StickerCategory.faces),
  StickerDef('wink', StickerCategory.faces),
  StickerDef('love', StickerCategory.faces),
  StickerDef('sad', StickerCategory.faces),
  StickerDef('wow', StickerCategory.faces),
  StickerDef('cool', StickerCategory.faces),
  StickerDef('sleepy', StickerCategory.faces),
  // Zettel & Klebeband
  StickerDef('noteYellow', StickerCategory.notes),
  StickerDef('notePink', StickerCategory.notes),
  StickerDef('noteBlue', StickerCategory.notes),
  StickerDef('noteGreen', StickerCategory.notes),
  StickerDef('tapeStripes', StickerCategory.notes, aspect: 4),
  StickerDef('tapeDots', StickerCategory.notes, aspect: 4),
  StickerDef('tapeMint', StickerCategory.notes, aspect: 4),
  StickerDef('tapeGrid', StickerCategory.notes, aspect: 4),
  // Deko
  StickerDef('sparkle', StickerCategory.deco),
  StickerDef('sun', StickerCategory.deco),
  StickerDef('moon', StickerCategory.deco),
  StickerDef('cloud', StickerCategory.deco, aspect: 1.5),
  StickerDef('flower', StickerCategory.deco),
  StickerDef('leaf', StickerCategory.deco),
  StickerDef('bubble', StickerCategory.deco, aspect: 1.3),
  StickerDef('bolt', StickerCategory.deco),
  StickerDef('coffee', StickerCategory.deco),
  StickerDef('trophy', StickerCategory.deco),
];

StickerDef? stickerById(String id) {
  for (final s in kStickers) {
    if (s.id == id) return s;
  }
  return null;
}

const _ink = Color(0xFF2B2B30);

Paint _fill(Color c) => Paint()
  ..color = c
  ..isAntiAlias = true;

Paint _line(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..isAntiAlias = true;

/// Zeichnet einen Sticker in [r].
void paintSticker(Canvas canvas, String id, Rect r) {
  final s = r.shortestSide;
  final c = r.center;
  final outline = math.max(1.2, s * 0.045);

  void face({
    required void Function() eyes,
    required void Function() mouth,
    Color color = const Color(0xFFFFCF3F),
  }) {
    final rad = s * 0.46;
    canvas.drawCircle(c, rad, _fill(color));
    canvas.drawCircle(c, rad, _line(_ink, outline));
    eyes();
    mouth();
  }

  void dotEyes() {
    canvas.drawCircle(c + Offset(-s * 0.15, -s * 0.08), s * 0.05, _fill(_ink));
    canvas.drawCircle(c + Offset(s * 0.15, -s * 0.08), s * 0.05, _fill(_ink));
  }

  Path star(Offset center, double outer, double inner, int points) {
    final p = Path();
    for (var i = 0; i < points * 2; i++) {
      final rr = i.isEven ? outer : inner;
      final a = -math.pi / 2 + i * math.pi / points;
      final pt = center + Offset(math.cos(a), math.sin(a)) * rr;
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  void note(Color color) {
    final n = Rect.fromCenter(center: c, width: s * 0.92, height: s * 0.92);
    canvas.drawRect(
      n.shift(Offset(s * 0.02, s * 0.03)),
      _fill(const Color(0x22000000)),
    );
    final fold = s * 0.18;
    final body = Path()
      ..moveTo(n.left, n.top)
      ..lineTo(n.right, n.top)
      ..lineTo(n.right, n.bottom - fold)
      ..lineTo(n.right - fold, n.bottom)
      ..lineTo(n.left, n.bottom)
      ..close();
    canvas.drawPath(body, _fill(color));
    canvas.drawPath(
      Path()
        ..moveTo(n.right, n.bottom - fold)
        ..lineTo(n.right - fold, n.bottom - fold)
        ..lineTo(n.right - fold, n.bottom)
        ..close(),
      _fill(Color.lerp(color, Colors.black, 0.15)!),
    );
  }

  void tape(Color base, void Function(Rect t) pattern) {
    final t = r.deflate(r.height * 0.08);
    final path = Path();
    const teeth = 6;
    path.moveTo(t.left, t.top);
    path.lineTo(t.right, t.top);
    for (var i = 0; i <= teeth; i++) {
      final y = t.top + t.height * i / teeth;
      path.lineTo(t.right - (i.isOdd ? t.height * 0.08 : 0), y);
    }
    path.lineTo(t.left, t.bottom);
    for (var i = teeth; i >= 0; i--) {
      final y = t.top + t.height * i / teeth;
      path.lineTo(t.left + (i.isOdd ? t.height * 0.08 : 0), y);
    }
    path.close();
    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(t, _fill(base.withValues(alpha: 0.85)));
    pattern(t);
    canvas.restore();
  }

  void label(String text, Color color) {
    final rr = RRect.fromRectAndRadius(
      r.deflate(s * 0.05),
      Radius.circular(s * 0.22),
    );
    canvas.drawRRect(rr, _fill(color));
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.white,
          fontSize: r.height * 0.42,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  void numberBadge(String n, Color color) {
    canvas.drawCircle(c, s * 0.44, _fill(color));
    final tp = TextPainter(
      text: TextSpan(
        text: n,
        style: TextStyle(
          color: Colors.white,
          fontSize: s * 0.5,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  switch (id) {
    case 'star':
      final p = star(c + Offset(0, s * 0.03), s * 0.47, s * 0.2, 5);
      canvas.drawPath(p, _fill(const Color(0xFFFFC53D)));
      canvas.drawPath(p, _line(const Color(0xFFD9961A), outline));
    case 'heart':
      final p = Path()
        ..moveTo(c.dx, r.top + s * 0.88)
        ..cubicTo(
          r.left - s * 0.12,
          r.top + s * 0.45,
          r.left + s * 0.18,
          r.top - s * 0.02,
          c.dx,
          r.top + s * 0.27,
        )
        ..cubicTo(
          r.right - s * 0.18,
          r.top - s * 0.02,
          r.right + s * 0.12,
          r.top + s * 0.45,
          c.dx,
          r.top + s * 0.88,
        )
        ..close();
      canvas.drawPath(p, _fill(const Color(0xFFFF5A6E)));
      canvas.drawCircle(
        Offset(c.dx - s * 0.2, r.top + s * 0.33),
        s * 0.06,
        _fill(Colors.white.withValues(alpha: 0.6)),
      );
    case 'check':
      canvas.drawCircle(c, s * 0.46, _fill(const Color(0xFF34B56A)));
      canvas.drawPath(
        Path()
          ..moveTo(c.dx - s * 0.22, c.dy + s * 0.01)
          ..lineTo(c.dx - s * 0.06, c.dy + s * 0.17)
          ..lineTo(c.dx + s * 0.23, c.dy - s * 0.15),
        _line(Colors.white, s * 0.1),
      );
    case 'cross':
      canvas.drawCircle(c, s * 0.46, _fill(const Color(0xFFE5484D)));
      final d = s * 0.17;
      canvas.drawLine(
        c - Offset(d, d),
        c + Offset(d, d),
        _line(Colors.white, s * 0.1),
      );
      canvas.drawLine(
        c + Offset(-d, d),
        c + Offset(d, -d),
        _line(Colors.white, s * 0.1),
      );
    case 'warning':
      final p = Path()
        ..moveTo(c.dx, r.top + s * 0.06)
        ..lineTo(r.right - s * 0.04, r.bottom - s * 0.08)
        ..lineTo(r.left + s * 0.04, r.bottom - s * 0.08)
        ..close();
      canvas.drawPath(p, _fill(const Color(0xFFFFB020)));
      canvas.drawPath(p, _line(const Color(0xFFD98A00), outline));
      canvas.drawLine(
        Offset(c.dx, r.top + s * 0.36),
        Offset(c.dx, r.top + s * 0.62),
        _line(_ink, s * 0.09),
      );
      canvas.drawCircle(Offset(c.dx, r.top + s * 0.76), s * 0.05, _fill(_ink));
    case 'question':
      canvas.drawCircle(c, s * 0.46, _fill(const Color(0xFF4C8DF6)));
      final tp = TextPainter(
        text: TextSpan(
          text: '?',
          style: TextStyle(
            color: Colors.white,
            fontSize: s * 0.62,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    case 'flag':
      canvas.drawLine(
        Offset(r.left + s * 0.22, r.top + s * 0.08),
        Offset(r.left + s * 0.22, r.bottom - s * 0.04),
        _line(_ink, s * 0.06),
      );
      canvas.drawPath(
        Path()
          ..moveTo(r.left + s * 0.25, r.top + s * 0.1)
          ..quadraticBezierTo(
            c.dx + s * 0.05,
            r.top,
            r.right - s * 0.1,
            r.top + s * 0.14,
          )
          ..lineTo(r.right - s * 0.1, r.top + s * 0.5)
          ..quadraticBezierTo(
            c.dx + s * 0.05,
            r.top + s * 0.38,
            r.left + s * 0.25,
            r.top + s * 0.48,
          )
          ..close(),
        _fill(const Color(0xFFE5484D)),
      );
    case 'pin':
      final head = Offset(c.dx, r.top + s * 0.32);
      canvas.drawLine(
        head,
        Offset(c.dx + s * 0.02, r.bottom - s * 0.04),
        _line(const Color(0xFF8A8F98), s * 0.06),
      );
      canvas.drawCircle(head, s * 0.26, _fill(const Color(0xFFE5484D)));
      canvas.drawCircle(
        head - Offset(s * 0.08, s * 0.08),
        s * 0.07,
        _fill(Colors.white.withValues(alpha: 0.55)),
      );
    case 'arrow':
      final y = c.dy;
      final p = Path()
        ..moveTo(r.left + r.width * 0.05, y - r.height * 0.16)
        ..lineTo(r.left + r.width * 0.6, y - r.height * 0.16)
        ..lineTo(r.left + r.width * 0.6, y - r.height * 0.4)
        ..lineTo(r.right - r.width * 0.04, y)
        ..lineTo(r.left + r.width * 0.6, y + r.height * 0.4)
        ..lineTo(r.left + r.width * 0.6, y + r.height * 0.16)
        ..lineTo(r.left + r.width * 0.05, y + r.height * 0.16)
        ..close();
      canvas.drawPath(p, _fill(const Color(0xFF4CC3BA)));
    case 'num1':
      numberBadge('1', const Color(0xFF4C8DF6));
    case 'num2':
      numberBadge('2', const Color(0xFF8B5CF6));
    case 'num3':
      numberBadge('3', const Color(0xFFEC4899));
    case 'todo':
      label('TO-DO', const Color(0xFFFF8A3D));
    case 'ok':
      label('OK', const Color(0xFF34B56A));
    case 'smile':
      face(
        eyes: dotEyes,
        mouth: () => canvas.drawArc(
          Rect.fromCenter(
            center: c + Offset(0, s * 0.02),
            width: s * 0.5,
            height: s * 0.4,
          ),
          0.35,
          math.pi - 0.7,
          false,
          _line(_ink, outline * 1.3),
        ),
      );
    case 'laugh':
      face(
        eyes: () {
          for (final dx in [-0.15, 0.15]) {
            canvas.drawArc(
              Rect.fromCenter(
                center: c + Offset(s * dx, -s * 0.07),
                width: s * 0.14,
                height: s * 0.12,
              ),
              math.pi,
              math.pi,
              false,
              _line(_ink, outline * 1.2),
            );
          }
        },
        mouth: () {
          final m = Path()
            ..moveTo(c.dx - s * 0.24, c.dy + s * 0.06)
            ..quadraticBezierTo(
              c.dx,
              c.dy + s * 0.42,
              c.dx + s * 0.24,
              c.dy + s * 0.06,
            )
            ..close();
          canvas.drawPath(m, _fill(_ink));
        },
      );
    case 'wink':
      face(
        eyes: () {
          canvas.drawCircle(
            c + Offset(-s * 0.15, -s * 0.08),
            s * 0.05,
            _fill(_ink),
          );
          canvas.drawLine(
            c + Offset(s * 0.08, -s * 0.08),
            c + Offset(s * 0.22, -s * 0.08),
            _line(_ink, outline * 1.2),
          );
        },
        mouth: () => canvas.drawArc(
          Rect.fromCenter(
            center: c + Offset(0, s * 0.04),
            width: s * 0.44,
            height: s * 0.34,
          ),
          0.4,
          math.pi - 0.8,
          false,
          _line(_ink, outline * 1.3),
        ),
      );
    case 'love':
      face(
        eyes: () {
          for (final dx in [-0.16, 0.16]) {
            final e = c + Offset(s * dx, -s * 0.09);
            final h = s * 0.08;
            canvas.drawPath(
              Path()
                ..moveTo(e.dx, e.dy + h)
                ..cubicTo(
                  e.dx - h * 1.6,
                  e.dy - h * 0.2,
                  e.dx - h * 0.5,
                  e.dy - h * 1.3,
                  e.dx,
                  e.dy - h * 0.3,
                )
                ..cubicTo(
                  e.dx + h * 0.5,
                  e.dy - h * 1.3,
                  e.dx + h * 1.6,
                  e.dy - h * 0.2,
                  e.dx,
                  e.dy + h,
                )
                ..close(),
              _fill(const Color(0xFFFF5A6E)),
            );
          }
        },
        mouth: () => canvas.drawArc(
          Rect.fromCenter(
            center: c + Offset(0, s * 0.04),
            width: s * 0.44,
            height: s * 0.34,
          ),
          0.4,
          math.pi - 0.8,
          false,
          _line(_ink, outline * 1.3),
        ),
      );
    case 'sad':
      face(
        color: const Color(0xFF8EC5FF),
        eyes: dotEyes,
        mouth: () => canvas.drawArc(
          Rect.fromCenter(
            center: c + Offset(0, s * 0.24),
            width: s * 0.4,
            height: s * 0.28,
          ),
          math.pi + 0.4,
          math.pi - 0.8,
          false,
          _line(_ink, outline * 1.3),
        ),
      );
    case 'wow':
      face(
        eyes: dotEyes,
        mouth: () => canvas.drawOval(
          Rect.fromCenter(
            center: c + Offset(0, s * 0.16),
            width: s * 0.16,
            height: s * 0.2,
          ),
          _fill(_ink),
        ),
      );
    case 'cool':
      face(
        eyes: () {
          final g = Paint()..color = _ink;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: c + Offset(-s * 0.15, -s * 0.08),
                width: s * 0.24,
                height: s * 0.14,
              ),
              Radius.circular(s * 0.05),
            ),
            g,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: c + Offset(s * 0.15, -s * 0.08),
                width: s * 0.24,
                height: s * 0.14,
              ),
              Radius.circular(s * 0.05),
            ),
            g,
          );
          canvas.drawLine(
            c + Offset(-s * 0.03, -s * 0.09),
            c + Offset(s * 0.03, -s * 0.09),
            _line(_ink, outline),
          );
        },
        mouth: () => canvas.drawArc(
          Rect.fromCenter(
            center: c + Offset(s * 0.04, s * 0.08),
            width: s * 0.3,
            height: s * 0.2,
          ),
          0.3,
          math.pi - 0.9,
          false,
          _line(_ink, outline * 1.3),
        ),
      );
    case 'sleepy':
      face(
        color: const Color(0xFFC9B8FF),
        eyes: () {
          for (final dx in [-0.15, 0.15]) {
            canvas.drawArc(
              Rect.fromCenter(
                center: c + Offset(s * dx, -s * 0.1),
                width: s * 0.14,
                height: s * 0.1,
              ),
              0,
              math.pi,
              false,
              _line(_ink, outline * 1.2),
            );
          }
        },
        mouth: () => canvas.drawCircle(
          c + Offset(0, s * 0.17),
          s * 0.05,
          _line(_ink, outline),
        ),
      );
    case 'noteYellow':
      note(const Color(0xFFFFE680));
    case 'notePink':
      note(const Color(0xFFFFB8D2));
    case 'noteBlue':
      note(const Color(0xFFAED8FF));
    case 'noteGreen':
      note(const Color(0xFFBDEFB0));
    case 'tapeStripes':
      tape(const Color(0xFFFFB8D2), (t) {
        final p = _line(Colors.white.withValues(alpha: 0.6), t.height * 0.18);
        for (
          var x = t.left - t.height;
          x < t.right + t.height;
          x += t.height * 0.6
        ) {
          canvas.drawLine(Offset(x, t.bottom), Offset(x + t.height, t.top), p);
        }
      });
    case 'tapeDots':
      tape(const Color(0xFFAED8FF), (t) {
        final p = _fill(Colors.white.withValues(alpha: 0.75));
        for (
          var x = t.left + t.height * 0.3;
          x < t.right;
          x += t.height * 0.55
        ) {
          for (
            var y = t.top + t.height * 0.28;
            y < t.bottom;
            y += t.height * 0.45
          ) {
            canvas.drawCircle(Offset(x, y), t.height * 0.08, p);
          }
        }
      });
    case 'tapeMint':
      tape(const Color(0xFF9EE6D0), (_) {});
    case 'tapeGrid':
      tape(const Color(0xFFFFE680), (t) {
        final p = _line(Colors.white.withValues(alpha: 0.6), 1);
        for (var x = t.left; x < t.right; x += t.height * 0.25) {
          canvas.drawLine(Offset(x, t.top), Offset(x, t.bottom), p);
        }
        for (var y = t.top; y < t.bottom; y += t.height * 0.25) {
          canvas.drawLine(Offset(t.left, y), Offset(t.right, y), p);
        }
      });
    case 'sparkle':
      canvas.drawPath(
        star(c, s * 0.46, s * 0.1, 4),
        _fill(const Color(0xFFFFC53D)),
      );
      canvas.drawPath(
        star(c + Offset(s * 0.3, -s * 0.3), s * 0.14, s * 0.04, 4),
        _fill(const Color(0xFFFFDD80)),
      );
    case 'sun':
      final ray = _line(const Color(0xFFFFB020), s * 0.06);
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        final d = Offset(math.cos(a), math.sin(a));
        canvas.drawLine(c + d * s * 0.33, c + d * s * 0.46, ray);
      }
      canvas.drawCircle(c, s * 0.25, _fill(const Color(0xFFFFC53D)));
    case 'moon':
      final m = Path()..addOval(Rect.fromCircle(center: c, radius: s * 0.4));
      final cut = Path()
        ..addOval(
          Rect.fromCircle(
            center: c + Offset(s * 0.18, -s * 0.12),
            radius: s * 0.34,
          ),
        );
      canvas.drawPath(
        Path.combine(PathOperation.difference, m, cut),
        _fill(const Color(0xFFFFD866)),
      );
    case 'cloud':
      final p = _fill(const Color(0xFFE8F1FF));
      final o = _line(const Color(0xFF9DB7DB), outline);
      final shape = Path()
        ..addOval(
          Rect.fromCircle(
            center: c + Offset(-r.width * 0.2, r.height * 0.08),
            radius: r.height * 0.28,
          ),
        )
        ..addOval(
          Rect.fromCircle(
            center: c + Offset(r.width * 0.02, -r.height * 0.08),
            radius: r.height * 0.36,
          ),
        )
        ..addOval(
          Rect.fromCircle(
            center: c + Offset(r.width * 0.24, r.height * 0.1),
            radius: r.height * 0.26,
          ),
        )
        ..addRect(
          Rect.fromLTRB(
            c.dx - r.width * 0.2,
            c.dy + r.height * 0.06,
            c.dx + r.width * 0.24,
            c.dy + r.height * 0.36,
          ),
        );
      final merged = Path.combine(PathOperation.union, shape, Path());
      canvas.drawPath(merged, p);
      canvas.drawPath(merged, o);
    case 'flower':
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3;
        canvas.drawCircle(
          c + Offset(math.cos(a), math.sin(a)) * s * 0.24,
          s * 0.17,
          _fill(const Color(0xFFFF9EC7)),
        );
      }
      canvas.drawCircle(c, s * 0.15, _fill(const Color(0xFFFFC53D)));
    case 'leaf':
      final p = Path()
        ..moveTo(r.left + s * 0.1, r.bottom - s * 0.1)
        ..quadraticBezierTo(
          r.left + s * 0.05,
          r.top + s * 0.1,
          r.right - s * 0.08,
          r.top + s * 0.08,
        )
        ..quadraticBezierTo(
          r.right - s * 0.1,
          r.bottom - s * 0.05,
          r.left + s * 0.1,
          r.bottom - s * 0.1,
        )
        ..close();
      canvas.drawPath(p, _fill(const Color(0xFF5DBB63)));
      canvas.drawLine(
        Offset(r.left + s * 0.1, r.bottom - s * 0.1),
        Offset(r.right - s * 0.25, r.top + s * 0.25),
        _line(const Color(0xFF3C8D42), outline),
      );
    case 'bubble':
      final b = Rect.fromLTRB(
        r.left + r.width * 0.04,
        r.top + r.height * 0.05,
        r.right - r.width * 0.04,
        r.bottom - r.height * 0.25,
      );
      final p = Path()
        ..addRRect(RRect.fromRectAndRadius(b, Radius.circular(b.height * 0.3)))
        ..moveTo(b.left + b.width * 0.22, b.bottom - 1)
        ..lineTo(b.left + b.width * 0.16, r.bottom - r.height * 0.04)
        ..lineTo(b.left + b.width * 0.42, b.bottom - 1)
        ..close();
      canvas.drawPath(p, _fill(Colors.white));
      canvas.drawPath(p, _line(_ink, outline));
    case 'bolt':
      canvas.drawPath(
        Path()
          ..moveTo(c.dx + s * 0.08, r.top + s * 0.04)
          ..lineTo(c.dx - s * 0.26, c.dy + s * 0.06)
          ..lineTo(c.dx - s * 0.02, c.dy + s * 0.06)
          ..lineTo(c.dx - s * 0.1, r.bottom - s * 0.04)
          ..lineTo(c.dx + s * 0.26, c.dy - s * 0.08)
          ..lineTo(c.dx + s * 0.02, c.dy - s * 0.08)
          ..close(),
        _fill(const Color(0xFFFFC53D)),
      );
    case 'coffee':
      final cup = Rect.fromLTRB(
        r.left + s * 0.14,
        r.top + s * 0.36,
        r.right - s * 0.28,
        r.bottom - s * 0.1,
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          cup,
          bottomLeft: Radius.circular(s * 0.14),
          bottomRight: Radius.circular(s * 0.14),
        ),
        _fill(const Color(0xFFB07A54)),
      );
      canvas.drawArc(
        Rect.fromLTRB(
          cup.right - s * 0.1,
          cup.top + s * 0.08,
          cup.right + s * 0.16,
          cup.top + s * 0.32,
        ),
        -math.pi / 2,
        math.pi,
        false,
        _line(const Color(0xFFB07A54), s * 0.06),
      );
      for (final dx in [0.3, 0.45]) {
        canvas.drawPath(
          Path()
            ..moveTo(r.left + s * dx, r.top + s * 0.3)
            ..quadraticBezierTo(
              r.left + s * (dx - 0.06),
              r.top + s * 0.2,
              r.left + s * dx,
              r.top + s * 0.1,
            ),
          _line(const Color(0xFF9AA0A8), outline),
        );
      }
    case 'trophy':
      final gold = _fill(const Color(0xFFFFC53D));
      canvas.drawPath(
        Path()
          ..moveTo(r.left + s * 0.26, r.top + s * 0.1)
          ..lineTo(r.right - s * 0.26, r.top + s * 0.1)
          ..quadraticBezierTo(
            r.right - s * 0.26,
            c.dy + s * 0.12,
            c.dx,
            c.dy + s * 0.14,
          )
          ..quadraticBezierTo(
            r.left + s * 0.26,
            c.dy + s * 0.12,
            r.left + s * 0.26,
            r.top + s * 0.1,
          )
          ..close(),
        gold,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(c.dx, c.dy + s * 0.24),
          width: s * 0.08,
          height: s * 0.2,
        ),
        gold,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(c.dx, r.bottom - s * 0.1),
            width: s * 0.4,
            height: s * 0.1,
          ),
          Radius.circular(s * 0.03),
        ),
        _fill(const Color(0xFFB07A54)),
      );
      for (final side in [-1.0, 1.0]) {
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(c.dx + side * s * 0.28, r.top + s * 0.24),
            width: s * 0.2,
            height: s * 0.22,
          ),
          side < 0 ? math.pi / 2 : -math.pi / 2,
          math.pi,
          false,
          _line(const Color(0xFFFFC53D), s * 0.05),
        );
      }
    default:
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(s * 0.15)),
        _fill(const Color(0x22000000)),
      );
  }
}
