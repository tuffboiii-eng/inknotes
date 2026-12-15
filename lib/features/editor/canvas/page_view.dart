import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/library_repository.dart';
import '../../../models/enums.dart';
import '../../library/widgets/new_notebook_sheet.dart';
import '../../paper/paper_painter.dart';
import '../editor_controller.dart';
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
    this.pdfBucket = 2,
    this.cover,
  });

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
            RepaintBoundary(child: CustomPaint(painter: _InkPainter(ink))),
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

class _LivePainter extends CustomPainter {
  _LivePainter(this.live, this.pageId) : super(repaint: live);
  final LiveInk live;
  final String pageId;

  @override
  void paint(Canvas canvas, Size size) {
    if (live.pageId != pageId) return;
    final s = live.stroke;
    if (s != null) paintLiveStroke(canvas, s);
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
