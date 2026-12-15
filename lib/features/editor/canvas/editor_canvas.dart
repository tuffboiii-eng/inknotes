import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../editor_controller.dart';
import '../ink/stroke.dart';
import '../tool_settings.dart';
import 'page_view.dart';
import 'selection_menu.dart';
import 'text_editor_box.dart';

const _pageGap = 28.0;

enum _Mode { ink, erase, lasso, move, resize, text }

const _topPad = 24.0;
const _addTileHeight = 120.0;

/// Die Notizfläche: alle Seiten untereinander, frei zoom- und verschiebbar.
///
/// * Apple Pencil (und Maus) zeichnen bzw. radieren
/// * Finger: 1 Finger verschiebt (mit Schwung), 2 Finger zoomen
/// * 2-Finger-Tippen = Widerrufen, 3-Finger-Tippen = Wiederholen
/// * Zeichnen mit dem Finger nur, wenn in den Einstellungen erlaubt
///   (Handballenerkennung: die Hand auf dem Display zeichnet nie)
///
/// Gerendert werden nur sichtbare Seiten. Zoom und Verschieben laufen über
/// eine einzige Transformation – dabei wird nichts neu gezeichnet.
class EditorCanvas extends ConsumerStatefulWidget {
  const EditorCanvas({
    super.key,
    required this.controller,
    required this.topInset,
    required this.onCurrentPage,
  });

  final EditorController controller;

  /// Platz oben für die schwebenden Werkzeugleisten.
  final double topInset;
  final ValueChanged<int> onCurrentPage;

  @override
  ConsumerState<EditorCanvas> createState() => EditorCanvasState();
}

class EditorCanvasState extends ConsumerState<EditorCanvas>
    with TickerProviderStateMixin {
  double _scale = 1;
  Offset _offset = Offset.zero;
  Size _view = Size.zero;
  bool _initialized = false;
  bool _userZoomed = false;
  int _currentPage = -1;

  List<Rect> _pageRects = const [];
  Rect _addTileRect = Rect.zero;
  Size _content = Size.zero;

  // Eingabe
  final Map<int, Offset> _touches = {};
  int? _drawPointer;
  bool _drawIsTouch = false;
  Rect? _drawPageRect;
  _Mode _mode = _Mode.ink;
  Offset _modeStart = Offset.zero;
  double _modeTravel = 0;

  // Einzelner Finger: Tippen erkennen (Text setzen, Auswahl aufheben)
  Offset? _tapDownPos;

  // Pinch / Pan
  Offset? _lastFocal;
  double? _lastSpan;
  VelocityTracker? _velocity;

  // Mehrfinger-Tippen
  DateTime? _tapStart;
  int _tapMaxFingers = 0;
  double _tapTravel = 0;

  // Schwung
  late final Ticker _ticker = createTicker(_onFling);
  Offset _flingVelocity = Offset.zero;
  Duration _lastTick = Duration.zero;

  EditorController get _c => widget.controller;

  // Animiertes Springen (Seite wählen, Einpassen)
  late final AnimationController _jump = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  )..addListener(_onJump);
  double _jumpFromScale = 1, _jumpToScale = 1;
  Offset _jumpFrom = Offset.zero, _jumpTo = Offset.zero;

  void _onJump() {
    final t = Curves.easeInOutCubic.transform(_jump.value);
    _setView(
      _jumpFromScale + (_jumpToScale - _jumpFromScale) * t,
      Offset.lerp(_jumpFrom, _jumpTo, t)!,
    );
  }

  void _animateTo(double scale, Offset offset) {
    _ticker.stop();
    _jumpFromScale = _scale;
    _jumpFrom = _offset;
    _jumpToScale = scale;
    _jumpTo = offset;
    _jump.forward(from: 0);
  }

  int get _pdfBucket {
    final px = _scale * MediaQuery.devicePixelRatioOf(context);
    return px > 2.6 ? 4 : (px > 1.1 ? 2 : 1);
  }

  @override
  void initState() {
    super.initState();
    _c.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(EditorCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.topInset != widget.topInset && _initialized) {
      // Leisten ein-/ausgeklappt: Inhalt gleitet mit.
      final delta = widget.topInset - oldWidget.topInset;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _animateTo(_scale, _offset + Offset(0, delta));
      });
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onControllerChanged);
    _ticker.dispose();
    _jump.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    _layout();
    if (!_initialized && _c.pagesLoaded && _view != Size.zero) _resetView();
    if (mounted) setState(() {});
  }

  // --------------------------------------------------------------- Layout

  void _layout() {
    final pages = _c.pages;
    if (pages.isEmpty) {
      _pageRects = const [];
      _content = Size.zero;
      return;
    }
    final maxW = pages.map((p) => p.width).reduce(math.max);
    var y = _topPad;
    final rects = <Rect>[];
    for (final p in pages) {
      rects.add(Rect.fromLTWH((maxW - p.width) / 2, y, p.width, p.height));
      y += p.height + _pageGap;
    }
    final lastW = pages.last.width;
    _addTileRect = Rect.fromLTWH((maxW - lastW) / 2, y, lastW, _addTileHeight);
    y += _addTileHeight + _pageGap * 2;
    _pageRects = rects;
    _content = Size(maxW, y);
  }

  double get _fitScale {
    if (_c.pages.isEmpty || _view.isEmpty) return 1;
    final first = _c.pages.first;
    final byWidth = (_view.width - 32) / _content.width;
    final byHeight = (_view.height - widget.topInset - 20) / first.height;
    // Hochformat: Seitenbreite. Querformat: etwas größer als „ganze Seite“,
    // damit die Schrift gut lesbar bleibt (wie bei gängigen Notiz-Apps).
    return math.max(0.1, math.min(byWidth, byHeight * 1.6));
  }

  double get _minScale => _fitScale * 0.5;
  double get _maxScale => _fitScale * 6;

  void _resetView() {
    _initialized = true;
    _scale = _fitScale;
    _offset = Offset(
      (_view.width - _content.width * _scale) / 2,
      widget.topInset + 4 - _topPad * _scale,
    );
    _clamp();
  }

  /// Hält die Seiten im sichtbaren Bereich.
  void _clamp() {
    final cw = _content.width * _scale;
    final ch = _content.height * _scale;
    double dx;
    if (cw <= _view.width) {
      dx = (_view.width - cw) / 2;
    } else {
      dx = _offset.dx.clamp(_view.width - cw - 24, 24.0);
    }
    final maxDy = widget.topInset + 4 - _topPad * _scale;
    final minDy = math.min(maxDy, _view.height - ch);
    final dy = _offset.dy.clamp(minDy, maxDy);
    _offset = Offset(dx, dy);
  }

  void _setView(double scale, Offset offset) {
    setState(() {
      _scale = scale;
      _offset = offset;
      _clamp();
    });
    _updateCurrentPage();
  }

  void _updateCurrentPage() {
    final centerY = (_view.height / 2 - _offset.dy) / _scale;
    var idx = 0;
    for (var i = 0; i < _pageRects.length; i++) {
      if (_pageRects[i].top - _pageGap <= centerY) idx = i;
    }
    if (idx != _currentPage) {
      _currentPage = idx;
      widget.onCurrentPage(idx);
    }
  }

  /// Springt zu einer Seite (z. B. nach „Seite hinzufügen“).
  void scrollToPage(int index, {bool animate = true}) {
    if (index < 0 || index >= _pageRects.length) return;
    final r = _pageRects[index];
    final target = Offset(_offset.dx, widget.topInset + 4 - r.top * _scale);
    if (animate) {
      _animateTo(_scale, target);
    } else {
      _setView(_scale, target);
    }
  }

  /// Scrollt so, dass [rect] (Seitenkoordinaten) auf Seite [index] gut
  /// sichtbar ist – z. B. für einen Suchtreffer.
  /// [anchorY] = gewünschte Höhe des Treffers (Anteil der Ansichtshöhe).
  void revealOnPage(int index, Rect rect, {double anchorY = 0.4}) {
    if (index < 0 || index >= _pageRects.length) return;
    final c = rect.shift(_pageRects[index].topLeft).center;
    final sx = _offset.dx + c.dx * _scale;
    final dx = sx < 40 || sx > _view.width - 40
        ? _view.width / 2 - c.dx * _scale
        : _offset.dx;
    _animateTo(_scale, Offset(dx, _view.height * anchorY - c.dy * _scale));
  }

  Offset _toWorld(Offset local) => (local - _offset) / _scale;

  // ---------------------------------------------------------------- Eingabe

  bool _isDrawingPointer(PointerDownEvent e, ToolSettings t) {
    switch (e.kind) {
      case PointerDeviceKind.stylus:
      case PointerDeviceKind.invertedStylus:
        return true;
      case PointerDeviceKind.mouse:
        return e.buttons == kPrimaryMouseButton;
      case PointerDeviceKind.touch:
        if (_touches.isNotEmpty || _drawPointer != null) return false;
        // Auswahl mit dem Finger verschieben
        if (t.tool == EditorTool.lasso &&
            _selectionHit(e.localPosition) != null) {
          return true;
        }
        if (t.tool == EditorTool.text || t.tool == EditorTool.lasso) {
          return false;
        }
        return t.fingerDrawing;
      default:
        return false;
    }
  }

  /// Seite unter einem Bildschirmpunkt: (Index, Seitenkoordinate).
  (int, Offset)? _pageAt(Offset screen) {
    final world = _toWorld(screen);
    for (var i = 0; i < _pageRects.length && i < _c.pages.length; i++) {
      if (_pageRects[i].contains(world)) {
        return (i, world - _pageRects[i].topLeft);
      }
    }
    return null;
  }

  /// Trifft der Punkt die Auswahl? Liefert den Modus (Verschieben/Größe).
  _Mode? _selectionHit(Offset screen) {
    final sel = _c.selection;
    if (sel.isEmpty) return null;
    final idx = _c.pages.indexWhere((p) => p.id == sel.pageId);
    if (idx < 0 || idx >= _pageRects.length) return null;
    final local = _toWorld(screen) - _pageRects[idx].topLeft;
    final r = sel.currentBounds.inflate(6);
    final handleR = math.max(14.0, 22 / _scale);
    if ((local - r.bottomRight).distance <= handleR) return _Mode.resize;
    if (r.inflate(4).contains(local)) return _Mode.move;
    return null;
  }

  /// Liegt der Punkt in der gerade bearbeiteten Textbox?
  bool _inEditingText(Offset screen) {
    final ed = _c.editing;
    final el = _c.editingElement;
    if (ed == null || el == null) return false;
    final idx = _c.pages.indexWhere((p) => p.id == ed.pageId);
    if (idx < 0 || idx >= _pageRects.length) return false;
    final local = _toWorld(screen) - _pageRects[idx].topLeft;
    return el.rect.inflate(10).contains(local);
  }

  void _textTap(Offset screen) {
    if (_inEditingText(screen)) return;
    final hit = _pageAt(screen);
    if (_c.editing != null) {
      _c.endText();
      // Direkt in eine andere Textbox wechseln
      if (hit != null && _c.textAt(_c.pages[hit.$1].id, hit.$2) == null) {
        return;
      }
    }
    if (hit == null) return;
    Haptics.light();
    _c.startText(_c.pages[hit.$1].id, hit.$2, ref.read(toolSettingsProvider));
  }

  double? _pressureOf(PointerEvent e) {
    if (e.kind != PointerDeviceKind.stylus &&
        e.kind != PointerDeviceKind.invertedStylus) {
      return null;
    }
    final max = e.pressureMax;
    final min = e.pressureMin;
    if (max <= min) return null;
    return ((e.pressure - min) / (max - min)).clamp(0.05, 1.0);
  }

  void _onPointerDown(PointerDownEvent e) {
    _ticker.stop();
    _jump.stop();
    final t = ref.read(toolSettingsProvider);

    // Tippen in die bearbeitete Textbox: das Textfeld übernimmt.
    if (_inEditingText(e.localPosition)) return;

    if (_drawPointer == null && _isDrawingPointer(e, t)) {
      final hit = _pageAt(e.localPosition);
      final selHit = t.tool == EditorTool.lasso
          ? _selectionHit(e.localPosition)
          : null;
      if (hit == null && selHit == null) {
        if (_c.editing != null) _c.endText();
        if (t.tool == EditorTool.lasso) _c.clearSelection();
        return;
      }
      final (i, local) =
          hit ??
          (() {
            final idx = _c.pages.indexWhere((p) => p.id == _c.selection.pageId);
            return (idx, _toWorld(e.localPosition) - _pageRects[idx].topLeft);
          })();
      final page = _c.pages[i];
      _drawPointer = e.pointer;
      _drawIsTouch = e.kind == PointerDeviceKind.touch;
      _drawPageRect = _pageRects[i];
      _modeStart = local;
      _modeTravel = 0;
      if (e.kind == PointerDeviceKind.invertedStylus ||
          t.tool == EditorTool.eraser) {
        _mode = _Mode.erase;
        _c.beginErase(page.id, local, t);
      } else if (t.tool == EditorTool.lasso) {
        if (selHit != null) {
          _mode = selHit;
          setState(() {});
        } else {
          _mode = _Mode.lasso;
          _c.beginLasso(page.id, local);
        }
      } else if (t.tool == EditorTool.text) {
        _mode = _Mode.text;
      } else {
        if (_c.editing != null) _c.endText();
        _mode = _Mode.ink;
        final p = _pressureOf(e);
        _c.beginStroke(
          page.id,
          InkPoint(local.dx, local.dy, p ?? 0.5),
          t,
          hasPressure: p != null,
        );
      }
      return;
    }

    if (e.kind == PointerDeviceKind.touch ||
        (e.kind == PointerDeviceKind.mouse &&
            e.buttons != kPrimaryMouseButton)) {
      // Zweiter Finger beim Finger-Zeichnen → Strich verwerfen und zoomen.
      if (_drawPointer != null && _drawIsTouch) {
        _cancelDrawing();
      }
      _touches[e.pointer] = e.localPosition;
      if (_touches.length == 1) {
        _tapDownPos = e.localPosition;
        _tapStart = DateTime.now();
        _tapMaxFingers = 1;
        _tapTravel = 0;
      } else {
        _tapMaxFingers = math.max(_tapMaxFingers, _touches.length);
      }
      _resetGestureAnchor();
    }
  }

  void _cancelDrawing() {
    switch (_mode) {
      case _Mode.erase:
        _c.endErase();
      case _Mode.ink:
        _c.cancelStroke();
      case _Mode.lasso:
        _c.live.clear();
      case _Mode.move:
      case _Mode.resize:
        _c.moveSelection(Offset.zero);
        _c.scaleSelection(1);
      case _Mode.text:
        break;
    }
    if (_drawPointer != null) _touches.remove(_drawPointer);
    _drawPointer = null;
  }

  void _resetGestureAnchor() {
    _lastFocal = _focal();
    _lastSpan = _span();
    _velocity = VelocityTracker.withKind(PointerDeviceKind.touch);
  }

  Offset _focal() {
    var sum = Offset.zero;
    for (final p in _touches.values) {
      sum += p;
    }
    return _touches.isEmpty ? Offset.zero : sum / _touches.length.toDouble();
  }

  double _span() {
    if (_touches.length < 2) return 0;
    final f = _focal();
    var s = 0.0;
    for (final p in _touches.values) {
      s += (p - f).distance;
    }
    return s / _touches.length;
  }

  void _onPointerMove(PointerMoveEvent e) {
    if (e.pointer == _drawPointer) {
      final world = _toWorld(e.localPosition);
      final local = world - _drawPageRect!.topLeft;
      final t = ref.read(toolSettingsProvider);
      _modeTravel += e.delta.distance;
      switch (_mode) {
        case _Mode.erase:
          _c.eraseTo(local, t);
        case _Mode.ink:
          final p = _pressureOf(e);
          _c.extendStroke(InkPoint(local.dx, local.dy, p ?? 0.5));
        case _Mode.lasso:
          _c.extendLasso(local);
        case _Mode.move:
          _c.moveSelection(local - _modeStart);
        case _Mode.resize:
          final b = _c.selection.bounds;
          final diag = b.bottomRight - b.topLeft;
          final v = local - b.topLeft;
          final len2 = diag.dx * diag.dx + diag.dy * diag.dy;
          if (len2 > 0) {
            _c.scaleSelection((v.dx * diag.dx + v.dy * diag.dy) / len2);
          }
        case _Mode.text:
          break;
      }
      return;
    }
    if (!_touches.containsKey(e.pointer)) return;
    _touches[e.pointer] = e.localPosition;
    _tapTravel += e.delta.distance;
    final focal = _focal();
    final span = _span();
    final lastFocal = _lastFocal ?? focal;
    var scale = _scale;
    if (_touches.length >= 2 && (_lastSpan ?? 0) > 0 && span > 0) {
      scale = (_scale * span / _lastSpan!).clamp(_minScale, _maxScale);
      _userZoomed = true;
    }
    // Weltpunkt unter dem alten Fokus bleibt unter dem neuen Fokus.
    final world = (lastFocal - _offset) / _scale;
    final offset = focal - world * scale;
    _velocity?.addPosition(e.timeStamp, focal);
    _lastFocal = focal;
    _lastSpan = span;
    _setView(scale, offset);
  }

  void _onPointerUp(PointerEvent e) {
    if (e.pointer == _drawPointer) {
      final cancel = e is PointerCancelEvent;
      switch (_mode) {
        case _Mode.erase:
          _c.endErase();
        case _Mode.ink:
          if (cancel) {
            _c.cancelStroke();
          } else if (_c.endStroke() != null) {
            Haptics.light();
          }
        case _Mode.lasso:
          if (_c.endLasso()) Haptics.light();
        case _Mode.move:
        case _Mode.resize:
          _c.commitSelectionTransform();
        case _Mode.text:
          if (!cancel && _modeTravel < 10) _textTap(e.localPosition);
      }
      _drawPointer = null;
      _mode = _Mode.ink;
      setState(() {});
      return;
    }
    if (!_touches.containsKey(e.pointer)) return;
    final wasSingle = _touches.length == 1;
    final velocity = _velocity?.getVelocity().pixelsPerSecond ?? Offset.zero;
    _touches.remove(e.pointer);

    if (_touches.isEmpty) {
      _checkMultiFingerTap();
      if (wasSingle && velocity.distance > 120 && _tapMaxFingers == 1) {
        _flingVelocity = velocity;
        _lastTick = Duration.zero;
        _ticker.start();
      }
    } else {
      _resetGestureAnchor();
    }
  }

  void _checkMultiFingerTap() {
    final start = _tapStart;
    _tapStart = null;
    if (start == null || _tapTravel > 18) return;
    if (DateTime.now().difference(start) > const Duration(milliseconds: 350)) {
      return;
    }
    if (_tapMaxFingers == 1 && _tapDownPos != null) {
      final t = ref.read(toolSettingsProvider);
      if (t.tool == EditorTool.text) {
        _textTap(_tapDownPos!);
      } else if (t.tool == EditorTool.lasso) {
        _c.clearSelection();
      } else if (_c.editing != null && !_inEditingText(_tapDownPos!)) {
        _c.endText();
      }
      return;
    }
    if (_tapMaxFingers == 2 && _c.canUndo) {
      Haptics.light();
      _c.undo();
    } else if (_tapMaxFingers == 3 && _c.canRedo) {
      Haptics.light();
      _c.redo();
    }
  }

  void _onFling(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 1 / 60
        : (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    final before = _offset;
    _setView(_scale, _offset + _flingVelocity * dt);
    // Exponentielle Abbremsung wie bei iOS-Scrollviews.
    _flingVelocity *= math.pow(0.0035, dt).toDouble();
    if (_flingVelocity.distance < 25 || (_offset - before).distance < 0.05) {
      _ticker.stop();
    }
  }

  void _onSignal(PointerSignalEvent e) {
    if (e is PointerScaleEvent) {
      // Browser: Strg + Mausrad bzw. Trackpad-Pinch.
      _ticker.stop();
      _zoomAround(e.localPosition, _scale * e.scale);
      return;
    }
    if (e is PointerScrollEvent) {
      _ticker.stop();
      final keys = HardwareKeyboard.instance;
      if (keys.isControlPressed || keys.isMetaPressed) {
        final factor = math.exp(-e.scrollDelta.dy / 300);
        _zoomAround(e.localPosition, _scale * factor);
      } else {
        _setView(_scale, _offset - e.scrollDelta);
      }
    }
  }

  void _zoomAround(Offset focal, double newScale) {
    final s = newScale.clamp(_minScale, _maxScale);
    final world = (focal - _offset) / _scale;
    _userZoomed = true;
    _setView(s, focal - world * s);
  }

  // Trackpad (Web/macOS)
  void _onPanZoomUpdate(PointerPanZoomUpdateEvent e) {
    _ticker.stop();
    final s = (_panZoomStartScale * e.scale).clamp(_minScale, _maxScale);
    final world = (e.localPosition - _offset) / _scale;
    final offset = e.localPosition - world * s + e.localPanDelta;
    _setView(s, offset);
  }

  double _panZoomStartScale = 1;

  /// Doppeltippen mit dem Finger: zurück auf Seitenbreite.
  void resetZoom() {
    final centerWorld = (_view.center(Offset.zero) - _offset) / _scale;
    final s = _fitScale;
    _userZoomed = false;
    _animateTo(s, _view.center(Offset.zero) - centerWorld * s);
  }

  // ---------------------------------------------------------- Auswahl-Menü

  Widget? _selectionMenu() {
    final sel = _c.selection;
    if (sel.isEmpty || _mode == _Mode.move || _mode == _Mode.resize) {
      return null;
    }
    final idx = _c.pages.indexWhere((p) => p.id == sel.pageId);
    if (idx < 0 || idx >= _pageRects.length) return null;
    final world = sel.currentBounds.inflate(6).shift(_pageRects[idx].topLeft);
    final screen = Rect.fromPoints(
      world.topLeft * _scale + _offset,
      world.bottomRight * _scale + _offset,
    );
    const menuH = 44.0;
    final above = screen.top - menuH - 12 > widget.topInset;
    final top = above
        ? screen.top - menuH - 12
        : math.min(screen.bottom + 16, _view.height - menuH - 8);
    return Positioned(
      left: 0,
      right: 0,
      top: top,
      child: Center(
        child: Transform.translate(
          offset: Offset(
            (screen.center.dx - _view.width / 2).clamp(
              -_view.width / 2 + 180,
              _view.width / 2 - 180,
            ),
            0,
          ),
          child: SelectionMenu(controller: _c),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- Build

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // Werkzeugwechsel: Auswahl bzw. Textbearbeitung beenden.
    ref.listen(toolSettingsProvider.select((t) => t.tool), (prev, next) {
      if (next != EditorTool.lasso) _c.clearSelection();
      if (next != EditorTool.text && _c.editing != null) _c.endText();
    });
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (size != _view) {
          final old = _view;
          _view = size;
          _layout();
          if (!_initialized) {
            if (_c.pagesLoaded) _resetView();
          } else if (!_userZoomed) {
            // Drehung / Split View: Weltpunkt in der Mitte bleibt in der Mitte.
            final centerWorld = (old.center(Offset.zero) - _offset) / _scale;
            _scale = _fitScale;
            _offset = size.center(Offset.zero) - centerWorld * _scale;
            _clamp();
          } else {
            _clamp();
          }
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _updateCurrentPage(),
          );
        }

        // Sichtbaren Weltausschnitt bestimmen (+ Puffer) → nur diese Seiten bauen.
        final visible = Rect.fromLTWH(
          -_offset.dx / _scale,
          -_offset.dy / _scale,
          _view.width / _scale,
          _view.height / _scale,
        ).inflate(300 / _scale);

        final children = <Widget>[];
        for (var i = 0; i < _pageRects.length && i < _c.pages.length; i++) {
          final r = _pageRects[i];
          if (!r.overlaps(visible)) continue;
          final meta = _c.pages[i];
          _c.ensureLoaded(meta.id);
          children.add(
            Positioned(
              key: ValueKey(meta.id),
              left: r.left,
              top: r.top,
              width: r.width,
              height: r.height,
              child: InkPageView(
                meta: meta,
                ink: _c.ink(meta.id),
                live: _c.live,
                pdfCache: _c.pdfCache,
                controller: _c,
                pdfBucket: _pdfBucket,
                cover: _c.cover,
              ),
            ),
          );
        }
        // Textbox in Bearbeitung
        final ed = _c.editing;
        final editEl = _c.editingElement;
        if (ed != null && editEl != null) {
          final idx = _c.pages.indexWhere((p) => p.id == ed.pageId);
          if (idx >= 0 && idx < _pageRects.length) {
            final origin = _pageRects[idx].topLeft;
            children.add(
              Positioned(
                key: ValueKey('edit-${editEl.id}'),
                left: origin.dx + editEl.rect.left,
                top: origin.dy + editEl.rect.top,
                width: editEl.rect.width,
                child: TextEditorBox(controller: _c, element: editEl),
              ),
            );
          }
        }
        if (_pageRects.isNotEmpty && _addTileRect.overlaps(visible)) {
          children.add(
            Positioned.fromRect(
              rect: _addTileRect,
              child: _AddPageTile(
                label: l.addPage,
                onTap: () async {
                  Haptics.light();
                  await _c.addPage();
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => scrollToPage(_pageRects.length - 1),
                  );
                },
              ),
            ),
          );
        }

        final matrix = Matrix4(
          _scale,
          0,
          0,
          0, //
          0,
          _scale,
          0,
          0, //
          0,
          0,
          1,
          0, //
          _offset.dx,
          _offset.dy,
          0,
          1,
        );

        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerUp,
          onPointerCancel: _onPointerUp,
          onPointerSignal: _onSignal,
          onPointerPanZoomStart: (_) => _panZoomStartScale = _scale,
          onPointerPanZoomUpdate: _onPanZoomUpdate,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onDoubleTap: resetZoom,
            child: ClipRect(
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Transform(
                      transform: matrix,
                      child: SizedBox(
                        width: _content.width,
                        height: _content.height,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: children,
                        ),
                      ),
                    ),
                  ),
                  ?_selectionMenu(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AddPageTile extends StatelessWidget {
  const _AddPageTile({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: context.accent.withValues(alpha: 0.6),
            width: 1.5,
          ),
          color: context.accent.withValues(alpha: 0.06),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(CupertinoIcons.add, color: context.accent, size: 26),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: context.accent,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
