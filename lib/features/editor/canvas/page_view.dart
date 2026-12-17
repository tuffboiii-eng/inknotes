import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/library_repository.dart';
import '../../../models/enums.dart';
import '../../library/widgets/new_notebook_sheet.dart';
import '../../paper/paper_painter.dart';
import '../editor_controller.dart';
import '../elements/page_element.dart';
import '../ink/stroke_renderer.dart';
import '../../pdf/pdf_service.dart';

/// Eine Seite im Editor: Papier, fertige Tinte und Live-Strich – jeweils in
/// einer eigenen Ebene (RepaintBoundary), damit beim Schreiben nur der
/// aktuelle Strich neu gezeichnet wird.
class InkPageView extends StatelessWidget {
  const InkPageView({
    super.key,
    required this.meta,
    required this.ink,
    required this.live,
    required this.pdfCache,
    required this.controller,
    this.pdfBucket = 2,
    this.cover,
  });

  final EditorController controller;

  /// Umschlag für Deckblatt-Seiten.
  final CoverStyle? cover;

  final PageMeta meta;
  final PageInk ink;
  final LiveInk live;
  final PdfPageCache pdfCache;

  /// Auflösung für PDF-Hintergründe (× 72 dpi), abhängig vom Zoom.
  final int pdfBucket;

  @override
  Widget build(BuildContext context) {
    final template = PaperTemplate
        .values[meta.template.clamp(0, PaperTemplate.values.length - 1)];
    final size = Size(meta.width, meta.height);
    return DecoratedBox(
      decoration: const BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: meta.isPdf
                  ? PdfPageImage(
                      cache: pdfCache,
                      pdfId: meta.pdfId!,
                      pageIndex: meta.pdfPageIndex!,
                      bucket: pdfBucket,
                    )
                  : CustomPaint(
                      painter: PaperPainter(
                        template: template,
                        pageSize: size,
                        paperColor: Color(meta.paperColor),
                        labels: plannerLabels(context),
                        cover: cover,
                      ),
                    ),
            ),
            RepaintBoundary(
              child: CustomPaint(painter: _ElementsPainter(ink, controller)),
            ),
            RepaintBoundary(
              child: CustomPaint(
                painter: _SearchHighlightPainter(controller, meta.id),
              ),
            ),
            RepaintBoundary(child: CustomPaint(painter: _InkPainter(ink))),
            RepaintBoundary(
              child: CustomPaint(
                painter: SelectionPainter(controller, meta.id),
              ),
            ),
            RepaintBoundary(
              child: CustomPaint(painter: _LivePainter(live, meta.id)),
            ),
          ],
        ),
      ),
    );
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.ink) : super(repaint: ink);
  final PageInk ink;

  @override
  void paint(Canvas canvas, Size size) {
    if (ink.strokes.isEmpty) return;
    canvas.drawPicture(ink.picture);
  }

  @override
  bool shouldRepaint(_InkPainter old) => old.ink != ink;
}

/// Hebt Suchtreffer wie mit einem Textmarker hervor.
class _SearchHighlightPainter extends CustomPainter {
  _SearchHighlightPainter(this.c, this.pageId)
    : super(repaint: c.searchHighlights);
  final EditorController c;
  final String pageId;

  @override
  void paint(Canvas canvas, Size size) {
    final h = c.searchHighlights.value;
    final rects = h.byPage[pageId];
    if (rects == null || rects.isEmpty) return;
    final fill = Paint()..color = const Color(0x66FFD60A);
    for (final r in rects) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, const Radius.circular(3)),
        fill,
      );
    }
    final active = h.activePage == pageId ? h.activeRect : null;
    if (active != null) {
      final rr = RRect.fromRectAndRadius(
        active.inflate(2),
        const Radius.circular(4),
      );
      canvas.drawRRect(rr, Paint()..color = const Color(0x88FF9F0A));
      canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFFFF9500),
      );
    }
  }

  @override
  bool shouldRepaint(_SearchHighlightPainter old) =>
      old.c != c || old.pageId != pageId;
}

class _ElementsPainter extends CustomPainter {
  _ElementsPainter(this.ink, this.c)
    : super(repaint: Listenable.merge([ink, c.images]));
  final PageInk ink;
  final EditorController c;

  @override
  void paint(Canvas canvas, Size size) {
    if (ink.elements.isEmpty) return;
    paintElements(canvas, ink.elements, c.image, hidden: ink.hiddenElements);
  }

  @override
  bool shouldRepaint(_ElementsPainter old) => old.ink != ink || old.c != c;
}

/// Zeichnet die Lasso-Auswahl: die ausgewählten Inhalte (mit laufender
/// Verschiebung/Skalierung), einen gestrichelten Rahmen und den Griff zum
/// Vergrößern.
class SelectionPainter extends CustomPainter {
  SelectionPainter(this.c, this.pageId)
    : super(repaint: Listenable.merge([c.selection, c.images]));
  final EditorController c;
  final String pageId;

  static const accent = Color(0xFF2FA89F);

  /// Abstand des Dreh-Griffs über der Auswahl (Seitenkoordinaten).
  static const rotateHandleGap = 26.0;

  @override
  void paint(Canvas canvas, Size size) {
    final sel = c.selection;
    if (sel.pageId != pageId) return;
    final anchor = sel.bounds.topLeft;
    final center = sel.currentBounds.center;
    canvas.save();
    if (sel.rotation != 0) {
      canvas.translate(center.dx, center.dy);
      canvas.rotate(sel.rotation);
      canvas.translate(-center.dx, -center.dy);
    }
    canvas.save();
    canvas.translate(anchor.dx + sel.delta.dx, anchor.dy + sel.delta.dy);
    canvas.scale(sel.scale);
    canvas.translate(-anchor.dx, -anchor.dy);
    paintElements(canvas, sel.elements, c.image);
    paintStrokes(canvas, sel.strokes, pageRect: Offset.zero & size);
    canvas.restore();

    final r = sel.currentBounds.inflate(6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, const Radius.circular(6)),
      Paint()..color = accent.withValues(alpha: 0.06),
    );
    _dashedRect(
      canvas,
      r,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    // Griff unten rechts
    canvas.drawCircle(r.bottomRight, 7, Paint()..color = Colors.white);
    canvas.drawCircle(
      r.bottomRight,
      7,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    // Dreh-Griff oben mittig
    final h = r.topCenter - const Offset(0, rotateHandleGap);
    canvas.drawLine(
      r.topCenter,
      h,
      Paint()
        ..color = accent
        ..strokeWidth = 1.4,
    );
    canvas.drawCircle(h, 7, Paint()..color = accent);
    canvas.drawCircle(
      h,
      7,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.restore();
  }

  void _dashedRect(Canvas canvas, Rect r, Paint p) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)));
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 6), p);
        d += 10;
      }
    }
  }

  @override
  bool shouldRepaint(SelectionPainter old) =>
      old.c != c || old.pageId != pageId;
}

class _LivePainter extends CustomPainter {
  _LivePainter(this.live, this.pageId) : super(repaint: live);
  final LiveInk live;
  final String pageId;

  @override
  void paint(Canvas canvas, Size size) {
    _paintLaser(canvas);
    if (live.pageId != pageId) return;
    final shape = live.shape;
    if (shape != null) paintElements(canvas, [shape], (_) => null);
    final s = live.stroke;
    if (s != null) paintLiveStroke(canvas, s);
    final lasso = live.lasso;
    if (lasso != null && lasso.length > 1) {
      final path = Path()..addPolygon(lasso, false);
      canvas.drawPath(
        Path()..addPolygon(lasso, true),
        Paint()..color = const Color(0x142FA89F),
      );
      final dash = Paint()
        ..color = const Color(0xFF2FA89F)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      for (final m in path.computeMetrics()) {
        var d = 0.0;
        while (d < m.length) {
          canvas.drawPath(m.extractPath(d, d + 6), dash);
          d += 10;
        }
      }
    }
    final c = live.eraserCenter;
    if (c != null) {
      canvas.drawCircle(
        c,
        live.eraserRadius,
        Paint()..color = const Color(0x22000000),
      );
      canvas.drawCircle(
        c,
        live.eraserRadius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x88000000),
      );
    }
  }

  void _paintLaser(Canvas canvas) {
    for (final t in live.laser) {
      if (t.pageId != pageId || t.points.isEmpty) continue;
      final o = t.opacity;
      if (o <= 0) continue;
      final path = Path()..moveTo(t.points.first.dx, t.points.first.dy);
      for (final p in t.points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      if (t.points.length == 1) {
        path.lineTo(t.points.first.dx + 0.1 / t.scale, t.points.first.dy);
      }
      final c = Color(t.color);
      // Leuchtender Rand + heller Kern
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = t.size * 2.4
          ..color = c.withValues(alpha: 0.28 * o)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 4 / t.scale),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = t.size
          ..color = c.withValues(alpha: o),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = t.size * 0.35
          ..color = Colors.white.withValues(alpha: 0.8 * o),
      );
    }
  }

  @override
  bool shouldRepaint(_LivePainter old) =>
      old.live != live || old.pageId != pageId;
}

/// Zeigt eine gerasterte PDF-Seite. Solange die gewünschte Auflösung noch
/// berechnet wird, bleibt die beste vorhandene sichtbar (kein Flackern).
class PdfPageImage extends StatefulWidget {
  const PdfPageImage({
    super.key,
    required this.cache,
    required this.pdfId,
    required this.pageIndex,
    required this.bucket,
  });

  final PdfPageCache cache;
  final String pdfId;
  final int pageIndex;
  final int bucket;

  @override
  State<PdfPageImage> createState() => _PdfPageImageState();
}

class _PdfPageImageState extends State<PdfPageImage> {
  ui.Image? _image;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PdfPageImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bucket != widget.bucket ||
        oldWidget.pdfId != widget.pdfId ||
        oldWidget.pageIndex != widget.pageIndex) {
      _load();
    }
  }

  void _load() {
    _image ??= widget.cache.best(widget.pdfId, widget.pageIndex);
    final exact = widget.cache.exact(
      widget.pdfId,
      widget.pageIndex,
      widget.bucket,
    );
    if (exact != null) {
      _image = exact;
      return;
    }
    final bucket = widget.bucket;
    widget.cache.render(widget.pdfId, widget.pageIndex, bucket).then((img) {
      if (!mounted || img == null || bucket != widget.bucket) return;
      setState(() => _image = img);
    });
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    return ColoredBox(
      color: Colors.white,
      child: img == null
          ? const Center(child: CupertinoActivityIndicator())
          : RawImage(
              image: img,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.medium,
            ),
    );
  }
}
