import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../models/enums.dart';
import 'cover_art.dart';

/// Zeichnet eine Papiervorlage. Arbeitet in Seitenkoordinaten (PDF-Punkte)
/// und skaliert auf die tatsächliche Größe – so sehen Vorschau, Editor und
/// späterer PDF-Export identisch aus.
class PaperPainter extends CustomPainter {
  PaperPainter({
    required this.template,
    required this.pageSize,
    required this.paperColor,
    this.labels = const PlannerLabels(),
    this.cover,
  });

  final PaperTemplate template;
  final Size pageSize;
  final Color paperColor;
  final PlannerLabels labels;

  /// Für die Titelseite ([PaperTemplate.cover]): Muster und Farbe des Covers.
  final CoverStyle? cover;

  bool get _darkPaper => paperColor.computeLuminance() < 0.3;

  @override
  void paint(Canvas canvas, Size size) {
    if (template.isCover) {
      final c =
          cover ?? const CoverStyle(CoverPattern.plain, Color(0xFF3E6FD8));
      paintCoverArt(canvas, size, c.pattern, c.color);
      _paintCoverTitle(canvas, size, c.title);
      return;
    }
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
      old.cover != cover ||
      old.labels != labels;
}

/// Muster und Farbe eines Notizbuch-Covers.
@immutable
class CoverStyle {
  const CoverStyle(this.pattern, this.color, {this.title = ''});
  final CoverPattern pattern;
  final Color color;
  final String title;

  @override
  bool operator ==(Object other) =>
      other is CoverStyle &&
      other.pattern == pattern &&
      other.color == color &&
      other.title == title;
  @override
  int get hashCode => Object.hash(pattern, color, title);
}

/// Titel-Etikett auf der Deckblatt-Seite (wie auf dem Cover in der Bibliothek).
void _paintCoverTitle(Canvas canvas, Size size, String title) {
  if (title.trim().isEmpty) return;
  final w = size.width * 0.56;
  final fontSize = (w / 11).clamp(10.0, 40.0);
  final tp = TextPainter(
    text: TextSpan(
      text: title,
      style: TextStyle(
        fontSize: fontSize,
        height: 1.15,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF2B2B2B),
      ),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    maxLines: 2,
    ellipsis: '…',
  )..layout(maxWidth: w - fontSize * 1.2);
  final h = tp.height + fontSize * 1.0;
  final rect = Rect.fromLTWH(
    size.width * 0.5 - w / 2,
    size.height * 0.24,
    w,
    h,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(rect, Radius.circular(fontSize * 0.35)),
    Paint()..color = const Color(0xFFFDFBF6),
  );
  tp.paint(
    canvas,
    Offset(rect.center.dx - tp.width / 2, rect.center.dy - tp.height / 2),
  );
}

@immutable
class PlannerLabels {
  const PlannerLabels({
    this.week = 'Woche',
    this.notes = 'Notizen',
    this.days = const ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'],
    this.month = 'Monat',
    this.todo = 'To-do',
    this.summary = 'Zusammenfassung',
  });
  final String week;
  final String notes;
  final List<String> days;
  final String month;
  final String todo;
  final String summary;

  @override
  bool operator ==(Object other) =>
      other is PlannerLabels &&
      other.week == week &&
      other.notes == notes &&
      other.month == month &&
      other.todo == todo &&
      other.summary == summary &&
      other.days.join() == days.join();
  @override
  int get hashCode =>
      Object.hash(week, notes, month, todo, summary, days.join());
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
      _paintGrid(canvas, page, gridStep, line);
    case PaperTemplate.smallGrid:
      // 2,5 mm mit kräftigerer Linie alle 1 cm
      _paintGrid(canvas, page, gridStep / 2, line, major: 4, strong: strong);
    case PaperTemplate.largeGrid:
      // 1 cm Karo
      _paintGrid(canvas, page, gridStep * 2, line);
    case PaperTemplate.wideRuled:
      // 11 mm Linienabstand, Rand links
      for (var y = top + 8; y < page.height - 24; y += 31.18) {
        canvas.drawLine(Offset(0, y), Offset(page.width, y), line);
      }
      canvas.drawLine(
        const Offset(72, 0),
        Offset(72, page.height),
        Paint()
          ..color = const Color(0x66E0663D)
          ..strokeWidth = hairline * 1.3,
      );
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
    case PaperTemplate.cornell:
      _paintCornell(canvas, page, line, strong, dark, labels, hairline);
    case PaperTemplate.legalPad:
      for (var y = top; y < page.height - 24; y += step) {
        canvas.drawLine(Offset(0, y), Offset(page.width, y), line);
      }
      final red = Paint()
        ..color = const Color(0x99D9534F)
        ..strokeWidth = hairline * 1.2;
      canvas.drawLine(const Offset(58, 0), Offset(58, page.height), red);
      canvas.drawLine(const Offset(62, 0), Offset(62, page.height), red);
      canvas.drawLine(
        Offset(0, top - step),
        Offset(page.width, top - step),
        Paint()
          ..color = strong
          ..strokeWidth = hairline * 1.6,
      );
    case PaperTemplate.todo:
      _paintTodo(canvas, page, line, strong, dark, labels, hairline);
    case PaperTemplate.monthly:
      _paintMonthly(canvas, page, line, strong, dark, labels, hairline);
    case PaperTemplate.music:
      final staff = Paint()
        ..color = strong
        ..strokeWidth = hairline;
      const margin = 40.0;
      const lineGap = 7.0;
      const staffGap = 46.0;
      for (
        var y = 70.0;
        y + lineGap * 4 < page.height - margin;
        y += lineGap * 4 + staffGap
      ) {
        for (var i = 0; i < 5; i++) {
          final yy = y + i * lineGap;
          canvas.drawLine(
            Offset(margin, yy),
            Offset(page.width - margin, yy),
            staff,
          );
        }
        canvas.drawLine(
          Offset(margin, y),
          Offset(margin, y + lineGap * 4),
          staff,
        );
        canvas.drawLine(
          Offset(page.width - margin, y),
          Offset(page.width - margin, y + lineGap * 4),
          staff,
        );
      }
    case PaperTemplate.cover:
      break;
  }
}

void _label(
  Canvas canvas,
  String text,
  Offset at,
  double size,
  Color color, {
  FontWeight w = FontWeight.w600,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(color: color, fontSize: size, fontWeight: w),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, at);
}

Color _textColor(bool dark) =>
    dark ? const Color(0xAAFFFFFF) : const Color(0xFF5A6B85);

void _paintCornell(
  Canvas canvas,
  Size page,
  Paint line,
  Color strong,
  bool dark,
  PlannerLabels labels,
  double hairline,
) {
  const headerH = 80.0;
  final cueW = page.width * 0.3;
  final summaryTop = page.height * 0.78;
  final border = Paint()
    ..color = strong
    ..strokeWidth = hairline * 1.4;
  for (var y = headerH + 22.68; y < summaryTop - 6; y += 22.68) {
    canvas.drawLine(Offset(cueW, y), Offset(page.width, y), line);
  }
  canvas.drawLine(Offset(0, headerH), Offset(page.width, headerH), border);
  canvas.drawLine(Offset(cueW, headerH), Offset(cueW, summaryTop), border);
  canvas.drawLine(
    Offset(0, summaryTop),
    Offset(page.width, summaryTop),
    border,
  );
  _label(
    canvas,
    labels.summary,
    Offset(20, summaryTop + 10),
    11,
    _textColor(dark),
  );
}

void _paintTodo(
  Canvas canvas,
  Size page,
  Paint line,
  Color strong,
  bool dark,
  PlannerLabels labels,
  double hairline,
) {
  const margin = 40.0;
  _label(
    canvas,
    labels.todo,
    const Offset(margin, margin),
    22,
    _textColor(dark),
    w: FontWeight.w700,
  );
  final box = Paint()
    ..color = strong
    ..style = PaintingStyle.stroke
    ..strokeWidth = hairline * 1.3;
  for (var y = margin + 64; y < page.height - margin; y += 28) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(margin, y - 15, 12, 12),
        const Radius.circular(2.5),
      ),
      box,
    );
    canvas.drawLine(
      Offset(margin + 22, y),
      Offset(page.width - margin, y),
      line,
    );
  }
}

void _paintMonthly(
  Canvas canvas,
  Size page,
  Paint line,
  Color strong,
  bool dark,
  PlannerLabels labels,
  double hairline,
) {
  const margin = 32.0;
  const headerH = 64.0;
  final text = _textColor(dark);
  _label(
    canvas,
    labels.month,
    const Offset(margin, margin),
    22,
    text,
    w: FontWeight.w700,
  );
  final border = Paint()
    ..color = strong
    ..style = PaintingStyle.stroke
    ..strokeWidth = hairline * 1.2;
  final gridTop = margin + headerH;
  final cellW = (page.width - margin * 2) / 7;
  final cellH = (page.height - gridTop - margin - 18) / 6;
  for (var d = 0; d < 7; d++) {
    final name = labels.days[d];
    _label(
      canvas,
      name.length > 2 ? name.substring(0, 2) : name,
      Offset(margin + d * cellW + 6, gridTop - 2),
      10,
      text,
    );
  }
  final top = gridTop + 18;
  canvas.drawRect(Rect.fromLTWH(margin, top, cellW * 7, cellH * 6), border);
  for (var c = 1; c < 7; c++) {
    canvas.drawLine(
      Offset(margin + c * cellW, top),
      Offset(margin + c * cellW, top + cellH * 6),
      line,
    );
  }
  for (var r = 1; r < 6; r++) {
    canvas.drawLine(
      Offset(margin, top + r * cellH),
      Offset(margin + cellW * 7, top + r * cellH),
      line,
    );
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
    this.cover,
  });

  final PaperTemplate template;
  final PaperFormat format;
  final Color paperColor;
  final PlannerLabels labels;
  final CoverStyle? cover;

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
          cover: cover,
        ),
      ),
    );
  }
}

/// Karopapier; mit [major] wird jede n-te Linie kräftiger gezeichnet.
void _paintGrid(
  Canvas canvas,
  Size page,
  double step,
  Paint line, {
  int major = 0,
  Color? strong,
}) {
  final bold = strong == null
      ? line
      : (Paint()
          ..color = strong
          ..strokeWidth = line.strokeWidth);
  var i = 1;
  for (var y = step; y < page.height; y += step, i++) {
    final p = major > 0 && i % major == 0 ? bold : line;
    canvas.drawLine(Offset(0, y), Offset(page.width, y), p);
  }
  i = 1;
  for (var x = step; x < page.width; x += step, i++) {
    final p = major > 0 && i % major == 0 ? bold : line;
    canvas.drawLine(Offset(x, 0), Offset(x, page.height), p);
  }
}
