import 'dart:ui' as ui;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../toolbar/editor_theme.dart';

/// Zuschneiden eines Bildes: liefert den neuen Ausschnitt (0…1 relativ zum
/// Originalbild) oder null bei Abbruch.
Future<Rect?> showCropDialog(
  BuildContext context,
  ui.Image image,
  Rect initial,
) {
  return showDialog<Rect>(
    context: context,
    builder: (_) => _CropDialog(image: image, initial: initial),
  );
}

class _CropDialog extends StatefulWidget {
  const _CropDialog({required this.image, required this.initial});
  final ui.Image image;
  final Rect initial;

  @override
  State<_CropDialog> createState() => _CropDialogState();
}

enum _Handle { tl, tr, bl, br, move }

class _CropDialogState extends State<_CropDialog> {
  late Rect _crop = widget.initial;
  _Handle? _drag;

  static const _minSize = 0.05;

  void _update(Offset delta, Size box) {
    final d = Offset(delta.dx / box.width, delta.dy / box.height);
    var r = _crop;
    switch (_drag) {
      case _Handle.tl:
        r = Rect.fromLTRB(
          (r.left + d.dx).clamp(0, r.right - _minSize),
          (r.top + d.dy).clamp(0, r.bottom - _minSize),
          r.right,
          r.bottom,
        );
      case _Handle.tr:
        r = Rect.fromLTRB(
          r.left,
          (r.top + d.dy).clamp(0, r.bottom - _minSize),
          (r.right + d.dx).clamp(r.left + _minSize, 1),
          r.bottom,
        );
      case _Handle.bl:
        r = Rect.fromLTRB(
          (r.left + d.dx).clamp(0, r.right - _minSize),
          r.top,
          r.right,
          (r.bottom + d.dy).clamp(r.top + _minSize, 1),
        );
      case _Handle.br:
        r = Rect.fromLTRB(
          r.left,
          r.top,
          (r.right + d.dx).clamp(r.left + _minSize, 1),
          (r.bottom + d.dy).clamp(r.top + _minSize, 1),
        );
      case _Handle.move:
        final dx = d.dx.clamp(-r.left, 1 - r.right);
        final dy = d.dy.clamp(-r.top, 1 - r.bottom);
        r = r.shift(Offset(dx, dy));
      case null:
        return;
    }
    setState(() => _crop = r);
  }

  _Handle _hit(Offset p, Size box) {
    final r = Rect.fromLTRB(
      _crop.left * box.width,
      _crop.top * box.height,
      _crop.right * box.width,
      _crop.bottom * box.height,
    );
    const grab = 28.0;
    if ((p - r.topLeft).distance < grab) return _Handle.tl;
    if ((p - r.topRight).distance < grab) return _Handle.tr;
    if ((p - r.bottomLeft).distance < grab) return _Handle.bl;
    if ((p - r.bottomRight).distance < grab) return _Handle.br;
    return _Handle.move;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final size = MediaQuery.sizeOf(context);
    final img = widget.image;
    final maxW = (size.width - 80).clamp(200.0, 720.0);
    final maxH = (size.height - 220).clamp(200.0, 620.0);
    final s = (maxW / img.width) < (maxH / img.height)
        ? maxW / img.width
        : maxH / img.height;
    final box = Size(img.width * s, img.height * s);

    return Center(
      child: PopoverSurface(
        width: box.width + 32,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l.crop,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      setState(() => _crop = Offset.zero & const Size(1, 1)),
                  child: Text(
                    l.resetCrop,
                    style: const TextStyle(color: EditorColors.textMuted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onPanStart: (d) => _drag = _hit(d.localPosition, box),
              onPanUpdate: (d) => _update(d.delta, box),
              onPanEnd: (_) => _drag = null,
              child: SizedBox(
                width: box.width,
                height: box.height,
                child: CustomPaint(painter: _CropPainter(img, _crop)),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    l.cancel,
                    style: const TextStyle(color: EditorColors.text),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: EditorColors.accent,
                  ),
                  icon: const Icon(LucideIcons.crop, size: 16),
                  onPressed: () => Navigator.of(context).pop(_crop),
                  label: Text(l.apply),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CropPainter extends CustomPainter {
  _CropPainter(this.image, this.crop);
  final ui.Image image;
  final Rect crop;

  @override
  void paint(Canvas canvas, Size size) {
    final dst = Offset.zero & size;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
    final r = Rect.fromLTRB(
      crop.left * size.width,
      crop.top * size.height,
      crop.right * size.width,
      crop.bottom * size.height,
    );
    // Außerhalb abdunkeln
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(dst),
        Path()..addRect(r),
      ),
      Paint()..color = const Color(0x99000000),
    );
    final line = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRect(r, line);
    // Drittel-Hilfslinien
    final thin = Paint()
      ..color = Colors.white.withValues(alpha: 0.4)
      ..strokeWidth = 0.8;
    for (var i = 1; i < 3; i++) {
      final x = r.left + r.width * i / 3;
      final y = r.top + r.height * i / 3;
      canvas.drawLine(Offset(x, r.top), Offset(x, r.bottom), thin);
      canvas.drawLine(Offset(r.left, y), Offset(r.right, y), thin);
    }
    // Eckgriffe
    final h = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const k = 16.0;
    for (final (c, dx, dy) in [
      (r.topLeft, 1.0, 1.0),
      (r.topRight, -1.0, 1.0),
      (r.bottomLeft, 1.0, -1.0),
      (r.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawLine(c, c + Offset(k * dx, 0), h);
      canvas.drawLine(c, c + Offset(0, k * dy), h);
    }
  }

  @override
  bool shouldRepaint(_CropPainter old) =>
      old.crop != crop || old.image != image;
}
