import 'package:material_ui/material_ui.dart';

import '../../../data/library_repository.dart';
import '../../../models/enums.dart';
import '../../library/widgets/new_notebook_sheet.dart';
import '../../paper/paper_painter.dart';
import '../editor_controller.dart';
import '../ink/stroke_renderer.dart';

/// Eine Seite im Editor: Papier, fertige Tinte und Live-Strich – jeweils in
/// einer eigenen Ebene (RepaintBoundary), damit beim Schreiben nur der
/// aktuelle Strich neu gezeichnet wird.
class InkPageView extends StatelessWidget {
  const InkPageView({
    super.key,
    required this.meta,
    required this.ink,
    required this.live,
  });

  final PageMeta meta;
  final PageInk ink;
  final LiveInk live;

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
              child: CustomPaint(
                painter: PaperPainter(
                  template: template,
                  pageSize: size,
                  paperColor: Color(meta.paperColor),
                  labels: plannerLabels(context),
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
