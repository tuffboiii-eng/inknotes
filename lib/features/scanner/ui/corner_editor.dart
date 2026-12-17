import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../cv/pipeline.dart';
import '../cv/quad.dart';
import '../scan_page.dart';
import 'scan_style.dart';

/// Ecken einer Aufnahme von Hand verschieben (mit Lupe).
class CornerEditor extends StatefulWidget {
  const CornerEditor({
    super.key,
    required this.page,
    required this.onCancel,
    required this.onDone,
  });

  final ScanPage page;
  final VoidCallback onCancel;
  final ValueChanged<Quad> onDone;

  @override
  State<CornerEditor> createState() => _CornerEditorState();
}

class _CornerEditorState extends State<CornerEditor> {
  late Quad _quad = widget.page.quad;
  ui.Image? _image;
  int? _drag;
  Offset _dragStart = Offset.zero;
  Offset _cornerStart = Offset.zero;

  @override
  void initState() {
    super.initState();
    widget.page.loadSourcePreview().then((img) {
      if (mounted) setState(() => _image = img);
    });
  }

  Size get _src => widget.page.sourceSize;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ColoredBox(
      color: ScanColors.background,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                l.scanCropHint,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: ScanColors.textMuted,
                  fontSize: 14,
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: LayoutBuilder(builder: _buildCanvas),
              ),
            ),
            _bottomBar(l),
          ],
        ),
      ),
    );
  }

  Widget _buildCanvas(BuildContext context, BoxConstraints c) {
    final box = Size(c.maxWidth, c.maxHeight);
    final rect = containRect(_src, box);
    final scale = rect.width / _src.width;
    Offset toScreen(Offset p) => rect.topLeft + p * scale;
    Offset toSource(Offset p) => (p - rect.topLeft) / scale;
    final screenQuad = _quad.map(toScreen);
    final img = _image;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _EditorPainter(
              image: img,
              imageRect: rect,
              quad: screenQuad,
            ),
          ),
        ),
        if (img == null)
          const Center(child: CupertinoActivityIndicator(color: Colors.white)),
        for (var i = 0; i < 4; i++)
          Positioned(
            left: screenQuad.points[i].dx - 28,
            top: screenQuad.points[i].dy - 28,
            width: 56,
            height: 56,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (d) {
                Haptics.selection();
                setState(() {
                  _drag = i;
                  _dragStart = d.globalPosition;
                  _cornerStart = _quad.points[i];
                });
              },
              onPanUpdate: (d) {
                final delta = (d.globalPosition - _dragStart) / scale;
                var p = _cornerStart + delta;
                p = Offset(
                  p.dx.clamp(0.0, _src.width),
                  p.dy.clamp(0.0, _src.height),
                );
                setState(() => _quad = _quad.withPoint(i, p));
              },
              onPanEnd: (_) => setState(() => _drag = null),
              child: const SizedBox.expand(),
            ),
          ),
        if (_drag != null && img != null)
          Positioned(
            // Lupe in der gegenüberliegenden oberen Ecke.
            left: screenQuad.points[_drag!].dx < box.width / 2
                ? box.width - 132
                : 4,
            top: 4,
            width: 128,
            height: 128,
            child: IgnorePointer(
              child: CustomPaint(
                painter: _LoupePainter(
                  image: img,
                  center:
                      toSource(screenQuad.points[_drag!]) *
                      (img.width / _src.width),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _bottomBar(AppLocalizations l) {
    Widget text(String label, VoidCallback onTap, {bool primary = false}) =>
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          onPressed: onTap,
          child: Text(
            label,
            style: TextStyle(
              color: primary ? ScanColors.blueBright : ScanColors.text,
              fontWeight: primary ? FontWeight.w600 : FontWeight.w500,
              fontSize: 16,
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
      child: Row(
        children: [
          text(l.cancel, widget.onCancel),
          const Spacer(),
          text(l.scanCornersAuto, () {
            Haptics.selection();
            setState(() => _quad = widget.page.autoQuad);
          }),
          text(l.scanCornersFull, () {
            Haptics.selection();
            setState(
              () => _quad = Quad.fromRect(0, 0, _src.width, _src.height),
            );
          }),
          const Spacer(),
          text(l.done, () {
            var q = _quad;
            if (!q.isConvex) q = Quad.ordered(q.points);
            if (!q.isConvex || q.area < 100) {
              q = fullFrameQuad(_src.width.round(), _src.height.round());
            }
            widget.onDone(q);
          }, primary: true),
        ],
      ),
    );
  }
}

class _EditorPainter extends CustomPainter {
  _EditorPainter({
    required this.image,
    required this.imageRect,
    required this.quad,
  });

  final ui.Image? image;
  final Rect imageRect;
  final Quad quad;

  @override
  void paint(Canvas canvas, Size size) {
    final img = image;
    if (img != null) paintScanImage(canvas, img, imageRect);
    // Außerhalb abdunkeln.
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(imageRect)
      ..addPath(roundedQuadPath(quad.points, 2), Offset.zero);
    canvas.drawPath(outside, Paint()..color = const Color(0x99000000));
    DetectionFramePainter(
      quad: quad,
      opacity: 1,
      ready: 0.3,
      pulse: 0,
    ).paint(canvas, size);
    // Größere, griffige Ecken.
    for (final p in quad.points) {
      canvas.drawCircle(
        p,
        14,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = ScanColors.blueBright.withValues(alpha: 0.8),
      );
    }
  }

  @override
  bool shouldRepaint(_EditorPainter old) =>
      old.image != image || old.quad != quad || old.imageRect != imageRect;
}

class _LoupePainter extends CustomPainter {
  _LoupePainter({required this.image, required this.center});

  final ui.Image image;

  /// Mittelpunkt in Pixeln von [image].
  final Offset center;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = Offset(r, r);
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    canvas.drawColor(Colors.black, BlendMode.src);
    final span = math.max(24.0, image.width / 14);
    canvas.drawImageRect(
      image,
      Rect.fromCenter(center: center, width: span, height: span),
      Rect.fromCircle(center: c, radius: r),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final cross = Paint()
      ..color = ScanColors.blueBright
      ..strokeWidth = 1.5;
    canvas.drawLine(c - const Offset(10, 0), c + const Offset(10, 0), cross);
    canvas.drawLine(c - const Offset(0, 10), c + const Offset(0, 10), cross);
    canvas.restore();
    canvas.drawCircle(
      c,
      r - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_LoupePainter old) =>
      old.center != center || old.image != image;
}
