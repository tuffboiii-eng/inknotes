import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../data/library_repository.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../canvas/page_view.dart';
import '../canvas/web_pen.dart';
import '../editor_controller.dart';
import '../ink/stroke.dart';
import '../ink/stroke_renderer.dart' show pencilPressureCurve;
import '../tool_settings.dart';
import '../toolbar/editor_theme.dart';
import 'accessory_state.dart';
import 'floating_card.dart' show CardButton;

/// Höhe des Zoom-Fensters am unteren Rand.
const double kZoomWindowHeight = 250;

/// Zoom-Ansicht: unten ein Fenster, das einen Ausschnitt der Seite groß
/// zeigt. Dort schreibt man bequem klein; der Ausschnitt ist auf der Seite
/// als blauer Rahmen zu sehen und lässt sich verschieben.
class ZoomWindow extends ConsumerStatefulWidget {
  const ZoomWindow({super.key, required this.controller, required this.page});

  final EditorController controller;
  final PageMeta page;

  @override
  ConsumerState<ZoomWindow> createState() => _ZoomWindowState();
}

enum _Act { ink, erase, pan }

class _ZoomWindowState extends ConsumerState<ZoomWindow> {
  final _boxKey = GlobalKey();
  int? _pointer;
  _Act _act = _Act.ink;
  double _maxX = 0;
  Rect _region = Rect.zero;
  double _k = 1;

  static int _webPenSeq = 0x50000000;

  EditorController get _c => widget.controller;
  AccessoryState get _s => AccessoryState.instance;
  Size get _pageSize => Size(widget.page.width, widget.page.height);

  @override
  void initState() {
    super.initState();
    if (WebPen.supported) WebPen.add(_onWebPen);
  }

  @override
  void dispose() {
    if (WebPen.supported) WebPen.remove(_onWebPen);
    if (_pointer != null) _finish();
    super.dispose();
  }

  Offset _toPage(Offset local) => _region.topLeft + local / _k;

  bool _isStylus(PointerEvent e) =>
      e.kind == PointerDeviceKind.stylus ||
      e.kind == PointerDeviceKind.invertedStylus;

  double? _pressureOf(PointerEvent e) {
    if (!_isStylus(e)) return null;
    final max = e.pressureMax, min = e.pressureMin;
    if (max <= min) return null;
    return pencilPressureCurve((e.pressure - min) / (max - min));
  }

  void _down(PointerDownEvent e) {
    if (_pointer != null) return;
    final t = ref.read(toolSettingsProvider);
    final draws =
        _isStylus(e) ||
        e.kind == PointerDeviceKind.mouse ||
        (e.kind == PointerDeviceKind.touch && t.fingerDrawing);
    _pointer = e.pointer;
    if (!draws) {
      _act = _Act.pan; // Finger verschiebt den Ausschnitt
      return;
    }
    final p = _toPage(e.localPosition);
    _maxX = p.dx;
    if (e.kind == PointerDeviceKind.invertedStylus ||
        t.tool == EditorTool.eraser) {
      _act = _Act.erase;
      _c.beginErase(widget.page.id, p, t);
      return;
    }
    var ts = t;
    if (t.tool != EditorTool.pen && t.tool != EditorTool.highlighter) {
      ref.read(toolSettingsProvider.notifier).selectTool(EditorTool.pen);
      ts = ref.read(toolSettingsProvider);
    }
    _act = _Act.ink;
    final pr = _pressureOf(e);
    _c.beginStroke(
      widget.page.id,
      InkPoint(p.dx, p.dy, pr ?? 0.5),
      ts,
      hasPressure: pr != null,
    );
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    switch (_act) {
      case _Act.pan:
        _s.setZoomRect(_region.shift(-e.localDelta / _k));
      case _Act.erase:
        _c.eraseTo(_toPage(e.localPosition), ref.read(toolSettingsProvider));
      case _Act.ink:
        final p = _toPage(e.localPosition);
        if (p.dx > _maxX) _maxX = p.dx;
        final pr = _pressureOf(e);
        _c.extendStroke(InkPoint(p.dx, p.dy, pr ?? 0.5));
    }
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _finish(cancel: e is PointerCancelEvent);
  }

  void _finish({bool cancel = false}) {
    final act = _act;
    _pointer = null;
    switch (act) {
      case _Act.pan:
        return;
      case _Act.erase:
        _c.endErase();
      case _Act.ink:
        final kind = _c.endStroke(
          scribbleErase: ref.read(toolSettingsProvider).scribbleErase,
        );
        if (kind != null) Haptics.light();
        // Am rechten Rand angekommen → Ausschnitt rückt weiter.
        if (!cancel &&
            _s.zoomAutoAdvance &&
            _maxX > _region.left + _region.width * 0.8) {
          _s.zoomAdvance(widget.page.id, _pageSize);
        }
    }
  }

  // Im Browser kommt der Pencil aus den DOM-Ereignissen (wie auf der Seite).
  bool _fromFlutterStylus(PointerEvent e) => WebPen.supported && _isStylus(e);
  int? _webPen;

  void _onWebPen(PenSample s) {
    if (!mounted) return;
    final box = _boxKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) return;
    final local = box.globalToLocal(s.position);
    switch (s.phase) {
      case PenPhase.down:
        final result = HitTestResult();
        WidgetsBinding.instance.hitTestInView(
          result,
          s.position,
          View.of(context).viewId,
        );
        if (!result.path.any((entry) => entry.target == box)) return;
        final id = _webPenSeq++;
        _webPen = id;
        _down(
          PointerDownEvent(
            pointer: id,
            kind: PointerDeviceKind.stylus,
            timeStamp: s.timeStamp,
            position: local,
            pressure: s.pressure,
            pressureMin: 0,
            pressureMax: 1,
            buttons: kPrimaryButton,
          ),
        );
      case PenPhase.move:
        final id = _webPen;
        if (id == null) return;
        _move(
          PointerMoveEvent(
            pointer: id,
            kind: PointerDeviceKind.stylus,
            timeStamp: s.timeStamp,
            position: local,
            pressure: s.pressure,
            pressureMin: 0,
            pressureMax: 1,
            buttons: kPrimaryButton,
          ),
        );
      case PenPhase.up:
      case PenPhase.cancel:
        final id = _webPen;
        if (id == null) return;
        _webPen = null;
        final ev = s.phase == PenPhase.up
            ? PointerUpEvent(
                pointer: id,
                kind: PointerDeviceKind.stylus,
                position: local,
              )
            : PointerCancelEvent(
                pointer: id,
                kind: PointerDeviceKind.stylus,
                position: local,
              );
        _up(ev);
    }
  }

  void _resize(double factor) {
    final r = _region;
    final w = (r.width * factor).clamp(_pageSize.width * 0.15, _pageSize.width);
    _s.setZoomRect(
      Rect.fromCenter(center: r.center, width: w, height: w * _s.zoomAspect),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([_s, _c]),
      builder: (context, _) {
        return Container(
          height: kZoomWindowHeight,
          decoration: BoxDecoration(
            color: EditorColors.toolbar,
            border: const Border(top: BorderSide(color: EditorColors.hairline)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x55000000),
                blurRadius: 18,
                offset: Offset(0, -4),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final aspect = c.maxHeight / c.maxWidth;
                    if ((aspect - _s.zoomAspect).abs() > 0.001) {
                      _s.zoomAspect = aspect;
                      WidgetsBinding.instance.addPostFrameCallback(
                        (_) => _s.changed(),
                      );
                    }
                    _region = _s.zoomRegion(widget.page.id, _pageSize);
                    _k = c.maxWidth / _region.width;
                    return _surface(c.biggest);
                  },
                ),
              ),
              const SizedBox(width: 10),
              _controls(l),
            ],
          ),
        );
      },
    );
  }

  Widget _surface(Size size) {
    final p = widget.page;
    return Listener(
      key: _boxKey,
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (!_fromFlutterStylus(e)) _down(e);
      },
      onPointerMove: (e) {
        if (!_fromFlutterStylus(e)) _move(e);
      },
      onPointerUp: (e) {
        if (!_fromFlutterStylus(e)) _up(e);
      },
      onPointerCancel: (e) {
        if (!_fromFlutterStylus(e)) _up(e);
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned(
              left: -_region.left * _k,
              top: -_region.top * _k,
              width: p.width,
              height: p.height,
              child: Transform.scale(
                scale: _k,
                alignment: Alignment.topLeft,
                child: InkPageView(
                  meta: p,
                  ink: _c.ink(p.id),
                  live: _c.live,
                  pdfCache: _c.pdfCache,
                  controller: _c,
                  pdfBucket: 3,
                  cover: _c.cover,
                ),
              ),
            ),
            // Markierung „hier rückt der Ausschnitt weiter“
            if (_s.zoomAutoAdvance)
              Positioned(
                left: size.width * 0.8,
                top: 0,
                bottom: 0,
                width: size.width * 0.2,
                child: IgnorePointer(
                  child: Container(
                    color: EditorColors.accent.withValues(alpha: 0.07),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _controls(AppLocalizations l) {
    final id = widget.page.id;
    return SizedBox(
      width: 92,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              CardButton(
                icon: LucideIcons.zoomOut,
                tooltip: l.zoomSmaller,
                onTap: () => _resize(1.2),
              ),
              CardButton(
                icon: LucideIcons.zoomIn,
                tooltip: l.zoomLarger,
                onTap: () => _resize(1 / 1.2),
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              CardButton(
                icon: LucideIcons.chevronLeft,
                tooltip: l.zoomBack,
                onTap: () => _s.setZoomRect(
                  _region.shift(Offset(-_region.width * 0.7, 0)),
                ),
              ),
              CardButton(
                icon: LucideIcons.chevronRight,
                tooltip: l.zoomForward,
                onTap: () => _s.zoomAdvance(id, _pageSize),
              ),
            ],
          ),
          CardButton(
            key: const ValueKey('zoom-newline'),
            icon: LucideIcons.cornerDownLeft,
            label: l.zoomNewLine,
            onTap: () => _s.zoomAdvance(id, _pageSize, newLine: true),
          ),
          CardButton(
            icon: LucideIcons.arrowRightToLine,
            label: l.zoomAuto,
            filled: _s.zoomAutoAdvance,
            onTap: () {
              _s.zoomAutoAdvance = !_s.zoomAutoAdvance;
              _s.changed();
            },
          ),
          CardButton(
            icon: LucideIcons.x,
            label: l.close,
            onTap: () => _s.close(Accessory.zoom),
          ),
        ],
      ),
    );
  }
}

/// Blauer Rahmen auf der Seite: zeigt den vergrößerten Ausschnitt; mit dem
/// Finger verschiebbar (der Stift schreibt einfach weiter auf der Seite).
class ZoomRegionBox extends StatelessWidget {
  const ZoomRegionBox({super.key, required this.scale, required this.onMove});

  /// Vergrößerung der Leinwand (Rahmenstärke bleibt am Bildschirm gleich).
  final double scale;

  /// Verschiebung in Seitenkoordinaten.
  final ValueChanged<Offset> onMove;

  static bool _grabs(PointerEvent e) =>
      e.kind == PointerDeviceKind.touch || e.kind == PointerDeviceKind.mouse;

  @override
  Widget build(BuildContext context) {
    final claimed = AccessoryState.instance.claimed;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) {
        if (_grabs(e) && claimed.isEmpty) claimed.add(e.pointer);
      },
      onPointerMove: (e) {
        if (claimed.contains(e.pointer)) onMove(e.localDelta);
      },
      onPointerUp: (e) => _release(e.pointer),
      onPointerCancel: (e) => _release(e.pointer),
      child: Container(
        decoration: BoxDecoration(
          color: EditorColors.accent.withValues(alpha: 0.08),
          border: Border.all(color: EditorColors.accent, width: 2 / scale),
          borderRadius: BorderRadius.circular(4 / scale),
        ),
      ),
    );
  }

  static void _release(int pointer) {
    // Erst nachdem auch die Leinwand das Ereignis gesehen hat.
    Future.microtask(() => AccessoryState.instance.claimed.remove(pointer));
  }
}
