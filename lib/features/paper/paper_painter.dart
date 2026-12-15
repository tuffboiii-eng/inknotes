import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../models/enums.dart';

/// Zeichnet eine Papiervorlage. Arbeitet in Seitenkoordinaten (PDF-Punkte)
/// und skaliert auf die tatsächliche Größe – so sehen Vorschau, Editor und
/// späterer PDF-Export identisch aus.
class PaperPainter extends CustomPainter {
  PaperPainter({
    required this.template,
    required this.pageSize,
    required this.paperColor,
    this.labels = const PlannerLabels(),
  });

  final PaperTemplate template;
  final Size pageSize;
  final Color paperColor;
  final PlannerLabels labels;

  bool get _darkPaper => paperColor.computeLuminance() < 0.3;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = paperColor);
    final scale = size.width / pageSize.width;
    canvas.save();
    canvas.scale(scale);
    paintTemplate(canvas, template, pageSize, _darkPaper, labels, scale: scale);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PaperPainter old) =>
      old.template != template ||
      old.pageSize != pageSize ||
      old.paperColor != paperColor ||
      old.labels != labels;
}

@immutable
class PlannerLabels {
  const PlannerLabels({
    this.week = 'Woche',
    this.notes = 'Notizen',
    this.days = const ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'],
  });
  final String week;
  final String notes;
  final List<String> days;

  @override
  bool operator ==(Object other) =>
      other is PlannerLabels && other.week == week && other.notes == notes;
  @override
  int get hashCode => Object.hash(week, notes);
}

/// Zeichnet nur die Linien/Punkte einer Vorlage in Seitenkoordinaten.
void paintTemplate(
  Canvas canvas,
  PaperTemplate template,
  Size page,
  bool dark,
  PlannerLabels labels, {
  double scale = 1,
}) {
  // Linien nie dünner als ca. ein Bildschirmpixel – auch in kleinen Vorschauen sichtbar.
  final hairline = math.max(0.6, 0.9 / scale);
  final lineColor = dark ? const Color(0x33FFFFFF) : const Color(0x2E3A5A8C);
  final strong = dark ? const Color(0x55FFFFFF) : const Color(0x553A5A8C);
  final line = Paint()
    ..color = lineColor
    ..strokeWidth = hairline;

  const step = 22.68; // 8 mm Linienabstand
  const gridStep = 14.17; // 5 mm Karo
  const top = 72.0;

  switch (template) {
    case PaperTemplate.blank:
      break;
    case PaperTemplate.lined:
      for (var y = top; y < page.height - 24; y += step) {
        canvas.drawLine(Offset(0, y), Offset(page.width, y), line);
      }
      canvas.drawLine(
        const Offset(64, 0),
        Offset(64, page.height),
        Paint()
          ..color = const Color(0x66E0663D)
          ..strokeWidth = hairline * 1.3,
      );
    case PaperTemplate.grid:
      for (var y = gridStep; y < page.height; y += gridStep) {
        canvas.drawLine(Offset(0, y), Offset(page.width, y), line);
      }
      for (var x = gridStep; x < page.width; x += gridStep) {
        canvas.drawLine(Offset(x, 0), Offset(x, page.height), line);
      }
    case PaperTemplate.dotted:
      // Alle Punkte als ein Pfad – ein einziger Zeichenaufruf.
      final r = math.max(0.8, 0.7 / scale);
      final dots = Path();
      for (var y = gridStep; y < page.height; y += gridStep) {
        for (var x = gridStep; x < page.width; x += gridStep) {
          dots.addOval(Rect.fromCircle(center: Offset(x, y), radius: r));
        }
      }
      canvas.drawPath(dots, Paint()..color = strong);
    case PaperTemplate.planner:
      _paintPlanner(canvas, page, line, strong, dark, labels, hairline);
  }
}

void _paintPlanner(
  Canvas canvas,
  Size page,
  Paint line,
  Color strong,
  bool dark,
  PlannerLabels labels,
  double hairline,
) {
  const margin = 36.0;
  const headerH = 56.0;
  final border = Paint()
    ..color = strong
    ..strokeWidth = hairline * 1.3
    ..style = PaintingStyle.stroke;
  final textColor = dark ? const Color(0xAAFFFFFF) : const Color(0xFF5A6B85);

  void label(
    String text,
    Offset at,
    double size, {
    FontWeight w = FontWeight.w600,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: textColor, fontSize: size, fontWeight: w),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
  }

  label(labels.week, const Offset(margin, margin), 20, w: FontWeight.w700);
  canvas.drawLine(
    Offset(margin, margin + headerH - 16),
    Offset(page.width - margin, margin + headerH - 16),
    border,
  );

  // 2 Spalten × 4 Zeilen: 7 Tage + Notizen.
  final gridTop = margin + headerH;
  final cellW = (page.width - margin * 2) / 2;
  final cellH = (page.height - gridTop - margin) / 4;
  for (var i = 0; i < 8; i++) {
    final col = i % 2;
    final row = i ~/ 2;
    final rect = Rect.fromLTWH(
      margin + col * cellW,
      gridTop + row * cellH,
      cellW,
      cellH,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(4), const Radius.circular(6)),
      border,
    );
    final title = i < 7 ? labels.days[i] : labels.notes;
    label(title, rect.topLeft + const Offset(14, 12), 12);
    for (var y = rect.top + 40; y < rect.bottom - 12; y += 20) {
      canvas.drawLine(
        Offset(rect.left + 14, y),
        Offset(rect.right - 14, y),
        line,
      );
    }
  }
}

/// Kleine Vorschaukachel einer Vorlage (für Auswahl-Dialoge).
class PaperPreview extends StatelessWidget {
  const PaperPreview({
    super.key,
    required this.template,
    this.format = PaperFormat.a4Portrait,
    this.paperColor = const Color(0xFFFFFFFF),
    this.labels = const PlannerLabels(),
  });

  final PaperTemplate template;
  final PaperFormat format;
  final Color paperColor;
  final PlannerLabels labels;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: format.width / format.height,
      child: CustomPaint(
        painter: PaperPainter(
          template: template,
          pageSize: format.size,
          paperColor: paperColor,
          labels: labels,
        ),
      ),
    );
  }
}
