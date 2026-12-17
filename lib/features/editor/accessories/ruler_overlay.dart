import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import 'accessory_state.dart';

/// Lineal über der Arbeitsfläche: ein Finger verschiebt es, zwei Finger
/// drehen es (rastet bei 0°, 45°, 90° … ein). Der Stift zeichnet an der
/// Kante entlang gerade Linien (siehe [AccessoryState.rulerGuide]).
class RulerOverlay extends StatefulWidget {
  const RulerOverlay({super.key});

  @override
  State<RulerOverlay> createState() => _RulerOverlayState();
}

class _RulerOverlayState extends State<RulerOverlay> {
  final _s = AccessoryState.instance;
  final _box = GlobalKey();
  final Map<int, Offset> _pointers = {};
  double _startAngle = 0;
  double _startVector = 0;
  Offset _startMid = Offset.zero;
  Offset _startCenter = Offset.zero;
  bool _snappedAngle = false;

  Offset _local(Offset global) {
    final box = _box.currentContext?.findRenderObject() as RenderBox?;
    return box?.globalToLocal(global) ?? global;
  }

  void _restart() {
    final pts = _pointers.values.toList();
    _startCenter = _s.rulerCenter ?? Offset.zero;
    _startAngle = _s.rulerAngle;
    if (pts.length >= 2) {
      final v = pts[1] - pts[0];
      _startVector = math.atan2(v.dy, v.dx);
      _startMid = (pts[0] + pts[1]) / 2;
    } else if (pts.isNotEmpty) {
      _startMid = pts.first;
    }
  }

  void _down(PointerDownEvent e) {
    // Der Stift zeichnet (an der Kante entlang), Finger und Maus bewegen.
    if (e.kind == PointerDeviceKind.stylus ||
        e.kind == PointerDeviceKind.invertedStylus) {
      return;
    }
    _s.claimed.add(e.pointer);
    _pointers[e.pointer] = _local(e.position);
    _restart();
  }

  void _move(PointerMoveEvent e) {
    if (!_pointers.containsKey(e.pointer)) return;
    _pointers[e.pointer] = _local(e.position);
    final pts = _pointers.values.toList();
    if (pts.length >= 2) {
      final v = pts[1] - pts[0];
      var angle = _startAngle + (math.atan2(v.dy, v.dx) - _startVector);
      // Bei 0°, 45°, 90° … einrasten.
      const step = math.pi / 4;
      final snap = (angle / step).round() * step;
      final near = (angle - snap).abs() < 0.035;
      if (near) angle = snap;
      if (near && !_snappedAngle) Haptics.selection();
      _snappedAngle = near;
      final mid = (pts[0] + pts[1]) / 2;
      _s.rulerAngle = angle;
      _s.rulerCenter = _startCenter + (mid - _startMid);
    } else {
      _s.rulerCenter = _startCenter + (pts.first - _startMid);
    }
    _s.changed();
  }

  void _up(PointerEvent e) {
    if (_pointers.remove(e.pointer) == null) return;
    // Erst nach der Zeichenfläche freigeben (gleiches Ereignis).
    scheduleMicrotask(() => _s.claimed.remove(e.pointer));
    _restart();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest;
        _s.rulerLength = math.min(
          1100,
          math.sqrt(size.width * size.width + size.height * size.height) * 0.8,
        );
        _s.rulerCenter ??= Offset(size.width / 2, size.height * 0.45);
        return ListenableBuilder(
          listenable: _s,
          builder: (context, _) {
            final center = _s.rulerCenter!;
            final len = _s.rulerLength;
            const w = AccessoryState.rulerWidth;
            return Stack(
              key: _box,
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: center.dx - len / 2,
                  top: center.dy - w / 2,
                  width: len,
                  height: w,
                  child: Transform.rotate(
                    angle: _s.rulerAngle,
                    child: Listener(
                      behavior: HitTestBehavior.translucent,
                      onPointerDown: _down,
                      onPointerMove: _move,
                      onPointerUp: _up,
                      onPointerCancel: _up,
                      child: CustomPaint(
                        size: Size(len, w),
                        painter: _RulerPainter(_s.rulerAngle),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _RulerPainter extends CustomPainter {
  _RulerPainter(this.angle);
  final double angle;

  /// Ein Zentimeter in logischen Pixeln (96 dpi).
  static const cm = 37.8;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(10),
    );
    canvas.drawRRect(
      r.shift(const Offset(0, 3)),
      Paint()
        ..color = const Color(0x33000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawRRect(r, Paint()..color = const Color(0xE6F4F6F9));
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x55000000),
    );
    final tick = Paint()
      ..color = const Color(0xCC2A2F38)
      ..strokeWidth = 1;
    final mm = cm / 10;
    final n = (size.width / mm).floor();
    final start = (size.width - n * mm) / 2;
    for (var i = 0; i <= n; i++) {
      final x = start + i * mm;
      final h = i % 10 == 0 ? 16.0 : (i % 5 == 0 ? 11.0 : 6.0);
      canvas.drawLine(Offset(x, 0), Offset(x, h), tick);
      canvas.drawLine(Offset(x, size.height), Offset(x, size.height - h), tick);
      if (i % 10 == 0 && i > 0 && i < n) {
        final tp = TextPainter(
          text: TextSpan(
            text: '${i ~/ 10}',
            style: const TextStyle(fontSize: 10, color: Color(0xCC2A2F38)),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x - tp.width / 2, 18));
      }
    }
    // Winkel in der Mitte.
    var deg = (-angle * 180 / math.pi) % 180;
    if (deg < 0) deg += 180;
    final label = TextPainter(
      text: TextSpan(
        text: '${deg.round()}°',
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: size.center(Offset.zero),
        width: label.width + 18,
        height: 22,
      ),
      const Radius.circular(11),
    );
    canvas.drawRRect(pill, Paint()..color = const Color(0xFF2FA89F));
    label.paint(
      canvas,
      size.center(Offset.zero) - Offset(label.width / 2, label.height / 2),
    );
  }

  @override
  bool shouldRepaint(_RulerPainter old) => old.angle != angle;
}
