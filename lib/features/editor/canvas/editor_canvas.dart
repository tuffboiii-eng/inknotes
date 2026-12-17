import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/haptics.dart';
import '../editor_controller.dart';
import '../accessories/accessory_state.dart';
import '../accessories/zoom_window.dart' show ZoomRegionBox;
import '../ink/stroke.dart';
import '../ink/stroke_renderer.dart' show pencilPressureCurve;
import '../tool_settings.dart';
import 'page_view.dart';
import 'selection_menu.dart';
import 'text_editor_box.dart';
import 'web_pen.dart';

enum _Mode { ink, erase, lasso, move, resize, rotate, text, shape, laser }

/// Abstand der Seite zum Rand der Arbeitsfläche (bei „ganze Seite“).
const _margin = 16.0;

/// Die Notizfläche: zeigt immer genau EINE Seite, zentriert und so groß wie
/// möglich (ohne Verzerrung). Zoomen mit zwei Fingern, verschieben nur
/// innerhalb der gezoomten Seite – zwischen Seiten wird nie gescrollt.
/// Seitenwechsel über die Seitenleiste, die Pfeile unten oder eine
/// Wischgeste mit einem Finger (wenn nicht gezoomt).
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
    this.bottomInset = 0,
  });

  final EditorController controller;

  /// Platz oben/unten für schwebende Bedienelemente.
  final double topInset;
  final double bottomInset;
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

  /// Angezeigte Seite (Index und ID – die ID hält die Seite fest, wenn davor
  /// Seiten eingefügt oder gelöscht werden).
  int _pageIndex = 0;
  String? _pageId;

  /// Alle Seiten; nur die angezeigte hat ein echtes Rechteck, die übrigen
  /// sind leer (werden weder gezeichnet noch getroffen).
  List<Rect> _pageRects = const [];
  Size _content = Size.zero;

  // Seitenwechsel-Animation (−1 = von links, 1 = von rechts)
  late final AnimationController _pageAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  int _pageDir = 0;

  // Wischgeste zum Blättern
  Offset? _swipeStart;
  Offset _swipeLast = Offset.zero;

  // Eingabe
  final Map<int, Offset> _touches = {};
  int? _drawPointer;
  bool _drawIsTouch = false;

  /// Letzte Stift-Aktivität: kurz danach (und währenddessen) sind Berührungen
  /// meist der aufliegende Handballen und werden ignoriert.
  DateTime _lastStylus = DateTime.fromMillisecondsSinceEpoch(0);

  /// Seite, Zeit und Position des letzten Stift-Ereignisses im laufenden
  /// Strich (um ein verlorenes „Stift abgehoben“ des Browsers zu erkennen).
  String? _drawPageId;
  Duration _lastDrawTime = Duration.zero;
  Offset _lastDrawPos = Offset.zero;
  bool get _stylusRecent =>
      DateTime.now().difference(_lastStylus) <
      const Duration(milliseconds: 1200);
  static bool _isStylus(PointerEvent e) =>
      e.kind == PointerDeviceKind.stylus ||
      e.kind == PointerDeviceKind.invertedStylus;
  Rect? _drawPageRect;
  _Mode _mode = _Mode.ink;
  Offset _modeStart = Offset.zero;
  double _modeTravel = 0;

  // Stift am Ende halten → Form erkennen
  Timer? _holdTimer;
  Offset _holdPos = Offset.zero;

  // Einzelner Finger: Tippen erkennen (Text setzen, Auswahl aufheben)
  Offset? _tapDownPos;

  // Pinch / Pan
  // Ansicht zu Beginn der Finger-Geste: setzt der Stift auf, während die
  // Hand noch aufliegt, war die „Geste“ der Handballen → zurücksetzen.
  double _gestureStartScale = 1;
  Offset _gestureStartOffset = Offset.zero;
  DateTime _gestureEnd = DateTime.fromMillisecondsSinceEpoch(0);
  bool _gestureMoved = false;
  // Erst echte Bewegung verschiebt/zoomt (aufliegende Hand zittert nur).
  bool _gestureCommitted = false;
  Offset _commitFocal = Offset.zero;
  double _commitSpan = 0;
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
    if (WebPen.supported) WebPen.add(_onWebPen);
  }

  // ---- Stift im Browser ---------------------------------------------------
  // Im Browser kommt der Pencil direkt aus den DOM-Ereignissen (siehe
  // [WebPen]); Flutters eigene Stift-Ereignisse ignoriert die Leinwand dann.
  final _listenerKey = GlobalKey();
  static int _webPenSeq = 0x40000000;
  int? _webPen;
  Offset _webPenLast = Offset.zero;

  bool _fromFlutterStylus(PointerEvent e) => WebPen.supported && _isStylus(e);

  void _onWebPen(PenSample s) {
    if (!mounted) return;
    final box = _listenerKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) return;
    final local = box.globalToLocal(s.position);
    final pointer = _webPen;
    switch (s.phase) {
      case PenPhase.down:
        if (pointer != null) {
          _handleUp(
            PointerUpEvent(
              pointer: pointer,
              kind: PointerDeviceKind.stylus,
              timeStamp: s.timeStamp,
              position: _webPenLast,
            ),
          );
          _webPen = null;
        }
        // Nur wenn der Stift wirklich auf der Leinwand aufsetzt (nicht auf
        // Leisten oder geöffneten Menüs darüber).
        final result = HitTestResult();
        WidgetsBinding.instance.hitTestInView(
          result,
          s.position,
          View.of(context).viewId,
        );
        if (!result.path.any((entry) => entry.target == box)) return;
        final id = _webPenSeq++;
        _webPen = id;
        _webPenLast = local;
        _handleDown(
          PointerDownEvent(
            pointer: id,
            kind: PointerDeviceKind.stylus,
            timeStamp: s.timeStamp,
            position: local,
            buttons: kPrimaryButton,
            pressure: s.pressure,
            pressureMin: 0,
            pressureMax: 1,
          ),
        );
      case PenPhase.move:
        if (pointer == null) return;
        final delta = local - _webPenLast;
        _webPenLast = local;
        _handleMove(
          PointerMoveEvent(
            pointer: pointer,
            kind: PointerDeviceKind.stylus,
            timeStamp: s.timeStamp,
            position: local,
            delta: delta,
            buttons: kPrimaryButton,
            pressure: s.pressure,
            pressureMin: 0,
            pressureMax: 1,
          ),
        );
      case PenPhase.up:
      case PenPhase.cancel:
        if (pointer == null) return;
        _webPen = null;
        _handleUp(
          s.phase == PenPhase.up
              ? PointerUpEvent(
                  pointer: pointer,
                  kind: PointerDeviceKind.stylus,
                  timeStamp: s.timeStamp,
                  position: local,
                )
              : PointerCancelEvent(
                  pointer: pointer,
                  kind: PointerDeviceKind.stylus,
                  timeStamp: s.timeStamp,
                  position: local,
                ),
        );
    }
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
    if (WebPen.supported) WebPen.remove(_onWebPen);
    _c.removeListener(_onControllerChanged);
    _holdTimer?.cancel();
    _ticker.dispose();
    _jump.dispose();
    _pageAnim.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    final before = _content;
    _layout();
    if (!_initialized && _c.pagesLoaded && _view != Size.zero) {
      _resetView();
    } else if (_initialized && before != _content) {
      // Andere Seitengröße (z. B. Seite gelöscht/gedreht): neu einpassen.
      _fitView();
    }
    if (mounted) setState(() {});
    if (_c.pages.isNotEmpty && _currentPage != _pageIndex) {
      _currentPage = _pageIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onCurrentPage(_pageIndex);
      });
    }
  }

  // --------------------------------------------------------------- Layout

  void _layout() {
    final pages = _c.pages;
    if (pages.isEmpty) {
      _pageRects = const [];
      _content = Size.zero;
      return;
    }
    // Angezeigte Seite über ihre ID wiederfinden.
    final byId = _pageId == null
        ? -1
        : pages.indexWhere((p) => p.id == _pageId);
    _pageIndex = byId >= 0 ? byId : _pageIndex.clamp(0, pages.length - 1);
    final page = pages[_pageIndex];
    _pageId = page.id;
    _pageRects = [
      for (var i = 0; i < pages.length; i++)
        i == _pageIndex
            ? Rect.fromLTWH(0, 0, page.width, page.height)
            : Rect.zero,
    ];
    _content = Size(page.width, page.height);
  }

  /// Verfügbare Arbeitsfläche (ohne die schwebenden Leisten).
  Rect get _workArea => Rect.fromLTRB(
    0,
    widget.topInset,
    _view.width,
    math.max(widget.topInset + 50, _view.height - widget.bottomInset),
  );

  /// „Ganze Seite“: so groß wie möglich, ohne Verzerrung.
  double get _fitScale {
    if (_content.isEmpty || _view.isEmpty) return 1;
    final a = _workArea.deflate(_margin);
    return math.max(
      0.05,
      math.min(a.width / _content.width, a.height / _content.height),
    );
  }

  double get _minScale => _fitScale;
  double get _maxScale => _fitScale * 20;

  void _resetView() {
    _initialized = true;
    _fitView();
  }

  void _fitView() {
    _userZoomed = false;
    _scale = _fitScale;
    _offset = Offset.zero;
    _clamp();
  }

  /// Hält die Seite in der Arbeitsfläche: kleiner als die Fläche → mittig,
  /// größer (gezoomt) → nur bis zum Seitenrand verschiebbar.
  void _clamp() {
    final a = _workArea;
    final cw = _content.width * _scale;
    final ch = _content.height * _scale;
    double axis(double offset, double start, double length, double size) {
      if (size <= length - 2 * _margin) return start + (length - size) / 2;
      final hi = start + _margin;
      final lo = start + length - size - _margin;
      return offset.clamp(lo, hi);
    }

    _offset = Offset(
      axis(_offset.dx, a.left, a.width, cw),
      axis(_offset.dy, a.top, a.height, ch),
    );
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
    if (_c.pages.isEmpty) return;
    if (_pageIndex != _currentPage) {
      _currentPage = _pageIndex;
      widget.onCurrentPage(_pageIndex);
    }
  }

  int get pageIndex => _pageIndex;

  /// Zeigt eine andere Seite (ersetzt die aktuelle, mit kurzer Animation).
  void scrollToPage(int index, {bool animate = true}) => showPage(index);

  void showPage(int index, {bool animate = true}) {
    if (_c.pages.isEmpty) return;
    index = index.clamp(0, _c.pages.length - 1);
    if (index == _pageIndex && _pageId == _c.pages[index].id) return;
    if (_drawPointer != null) _cancelDrawing();
    _ticker.stop();
    _jump.stop();
    _pageDir = index > _pageIndex ? 1 : -1;
    _pageIndex = index;
    _pageId = _c.pages[index].id;
    _c.clearSelection();
    if (_c.editing != null) _c.endText();
    setState(() {
      _layout();
      _fitView();
    });
    if (animate) {
      _pageAnim.forward(from: 0);
    } else {
      _pageAnim.value = 1;
    }
    _updateCurrentPage();
  }

  void nextPage() => showPage(_pageIndex + 1);
  void previousPage() => showPage(_pageIndex - 1);

  /// Zeigt die Seite [index] (für Suchtreffer). Die ganze Seite ist sichtbar,
  /// daher reicht der Seitenwechsel.
  void revealOnPage(int index, Rect rect, {double anchorY = 0.4}) {
    if (index != _pageIndex) showPage(index);
  }

  Offset _toWorld(Offset local) => (local - _offset) / _scale;

  // ---------------------------------------------------------------- Eingabe

  /// Werkzeug zeichnet nicht (Hand, „Nur lesen“): Stift und Maus verschieben
  /// dann wie ein Finger.
  bool _noDraw(ToolSettings t) =>
      t.tool == EditorTool.hand || (t.readOnly && t.tool != EditorTool.laser);

  bool _isDrawingPointer(PointerDownEvent e, ToolSettings t) {
    if (_noDraw(t)) return false;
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
        // Laserpointer funktioniert immer auch mit dem Finger.
        if (t.tool == EditorTool.laser) return true;
        return t.fingerDrawing;
      default:
        return false;
    }
  }

  /// Seite unter einem Bildschirmpunkt: (Index, Seitenkoordinate).
  (int, Offset)? _pageAt(Offset screen, {double slop = 0}) {
    final world = _toWorld(screen);
    for (var i = 0; i < _pageRects.length && i < _c.pages.length; i++) {
      if (_pageRects[i].inflate(slop / _scale).contains(world)) {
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
    // Punkt in das ungedrehte System der Auswahl zurückdrehen.
    final p = sel.rotation == 0
        ? local
        : _rotateAround(local, r.center, -sel.rotation);
    final handleR = math.max(14.0, 22 / _scale);
    final rotHandle =
        r.topCenter - const Offset(0, SelectionPainter.rotateHandleGap);
    if ((p - rotHandle).distance <= handleR) return _Mode.rotate;
    if ((p - r.bottomRight).distance <= handleR) return _Mode.resize;
    if (r.inflate(4).contains(p)) return _Mode.move;
    return null;
  }

  static Offset _rotateAround(Offset p, Offset c, double a) {
    final d = p - c;
    final cs = math.cos(a), sn = math.sin(a);
    return c + Offset(d.dx * cs - d.dy * sn, d.dx * sn + d.dy * cs);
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
    return pencilPressureCurve((e.pressure - min) / (max - min));
  }

  /// Finger, die gerade Zubehör bedienen (Lineal, Zoom-Bereich).
  bool _claimed(PointerEvent e) =>
      AccessoryState.instance.claimed.contains(e.pointer);

  /// Führungslinie am Lineal für den laufenden Strich.
  ({Offset origin, Offset dir})? _rulerGuide;

  /// Verschiebt das Ereignis auf die Führungslinie am Lineal.
  T _guided<T extends PointerEvent>(T e) {
    final g = _rulerGuide;
    if (g == null) return e;
    final p = AccessoryState.project(e.localPosition, g);
    final moved = e.position + (p - e.localPosition);
    return switch (e) {
      final PointerDownEvent d => d.copyWith(position: moved),
      final PointerMoveEvent m => m.copyWith(position: moved),
      final PointerUpEvent u => u.copyWith(position: moved),
      _ => e,
    } as T;
  }

  void _onPointerDown(PointerDownEvent e) {
    if (_claimed(e)) return;
    if (!_fromFlutterStylus(e)) _handleDown(e);
  }

  void _handleDown(PointerDownEvent e) {
    _ticker.stop();
    _jump.stop();
    final t = ref.read(toolSettingsProvider);

    // Stift an der Linealkante: Strich an der Kante entlang führen.
    if (_drawPointer == null &&
        (t.tool == EditorTool.pen || t.tool == EditorTool.highlighter) &&
        _isDrawingPointer(e, t)) {
      final width = t.tool == EditorTool.highlighter
          ? t.highlighterWidth
          : t.penWidth;
      _rulerGuide = AccessoryState.instance.rulerGuide(
        e.localPosition,
        width * _scale / 2,
      );
      if (_rulerGuide != null) e = _guided(e);
    } else if (_drawPointer == null) {
      _rulerGuide = null;
    }

    // Tippen in die bearbeitete Textbox: das Textfeld übernimmt.
    if (_inEditingText(e.localPosition)) return;

    if (_isStylus(e)) {
      _lastStylus = DateTime.now();
      // Der Stift hat Vorrang: ein Strich des Handballens (Finger-Zeichnen)
      // wird verworfen, ein hängengebliebener Stift-Strich abgeschlossen,
      // und laufende Finger-Gesten (Verschieben, Blättern) enden.
      if (_drawPointer != null) {
        if (_drawIsTouch) {
          _cancelDrawing();
        } else {
          _finishDrawing(cancel: false);
        }
      }
      // Liegt die Hand noch auf (oder gerade erst abgehoben) und hat sie
      // die Ansicht verschoben oder gezoomt: das war der Handballen.
      final handJustLifted =
          DateTime.now().difference(_gestureEnd) <
          const Duration(milliseconds: 250);
      if (_gestureMoved && (_touches.isNotEmpty || handJustLifted)) {
        _ticker.stop();
        _setView(_gestureStartScale, _gestureStartOffset);
      }
      _gestureMoved = false;
      _touches.clear();
      _swipeStart = null;
    } else if (e.kind == PointerDeviceKind.touch &&
        (_stylusRecent || (_drawPointer != null && !_drawIsTouch))) {
      // Handballen beim Schreiben: nicht zeichnen, nicht blättern.
      return;
    }

    if (_drawPointer == null && _isDrawingPointer(e, t)) {
      // Etwas Spielraum am Seitenrand, damit Striche am Rand beginnen können.
      final hit = _pageAt(
        e.localPosition,
        slop: e.kind == PointerDeviceKind.touch ? 0 : 24,
      );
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
      if (t.tool == EditorTool.laser) {
        _mode = _Mode.laser;
        _c.beginLaser(page.id, local, t, scale: _scale / _fitScale);
      } else if (e.kind == PointerDeviceKind.invertedStylus ||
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
      } else if (t.tool == EditorTool.shape && t.shapeTool != ShapeTool.auto) {
        if (_c.editing != null) _c.endText();
        _mode = _Mode.shape;
        _c.beginShapeDrag(page.id, local, t);
      } else {
        if (_c.editing != null) _c.endText();
        _mode = _Mode.ink;
        _drawPageId = page.id;
        _lastDrawTime = e.timeStamp;
        _lastDrawPos = e.localPosition;
        final p = _pressureOf(e);
        _c.beginStroke(
          page.id,
          InkPoint(local.dx, local.dy, p ?? 0.5),
          t,
          hasPressure: p != null,
        );
        _holdPos = e.localPosition;
        _armHold(t);
      }
      return;
    }

    if (e.kind == PointerDeviceKind.touch ||
        _noDraw(t) ||
        (e.kind == PointerDeviceKind.mouse &&
            e.buttons != kPrimaryMouseButton)) {
      // Zweiter Finger beim Finger-Zeichnen → Strich verwerfen und zoomen.
      if (_drawPointer != null && _drawIsTouch) {
        _cancelDrawing();
      }
      _touches[e.pointer] = e.localPosition;
      if (_touches.length == 1) {
        _gestureStartScale = _scale;
        _gestureStartOffset = _offset;
        _gestureMoved = false;
        _gestureCommitted = false;
        _swipeStart = e.localPosition;
        _swipeLast = e.localPosition;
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

  /// Startet bzw. verlängert die Halte-Erkennung (Form einrasten).
  void _armHold(ToolSettings t) {
    _holdTimer?.cancel();
    if (!t.holdToShape ||
        (t.tool != EditorTool.pen && t.tool != EditorTool.shape)) {
      return;
    }
    _holdTimer = Timer(const Duration(milliseconds: 650), () {
      if (_mode != _Mode.ink || _drawPointer == null) return;
      if (_c.snapActiveStroke() != null) Haptics.medium();
    });
  }

  void _cancelDrawing() {
    _holdTimer?.cancel();
    switch (_mode) {
      case _Mode.erase:
        _c.endErase();
      case _Mode.ink:
        _c.cancelStroke();
      case _Mode.lasso:
      case _Mode.shape:
        _c.live.clear();
      case _Mode.laser:
        _c.endLaser();
      case _Mode.move:
      case _Mode.resize:
      case _Mode.rotate:
        _c.moveSelection(Offset.zero);
        _c.scaleSelection(1);
        _c.rotateSelection(0);
      case _Mode.text:
        break;
    }
    if (_drawPointer != null) _touches.remove(_drawPointer);
    _drawPointer = null;
  }

  void _resetGestureAnchor() {
    _lastFocal = _focal();
    _lastSpan = _span();
    _commitFocal = _lastFocal!;
    _commitSpan = _lastSpan!;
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
    if (_claimed(e)) return;
    if (!_fromFlutterStylus(e)) _handleMove(e);
  }

  void _handleMove(PointerMoveEvent e) {
    if (_isStylus(e)) _lastStylus = DateTime.now();
    if (e.pointer == _drawPointer && _rulerGuide != null) e = _guided(e);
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
          // Safari meldet das Abheben des Stifts nicht immer: dann kommt der
          // nächste Buchstabe als „Bewegung“ des alten Strichs – erkennbar an
          // einer Pause mit Sprung. Den alten Strich abschließen und einen
          // neuen beginnen, statt beide zu verbinden.
          final gap = e.timeStamp - _lastDrawTime;
          final jump = (e.localPosition - _lastDrawPos).distance;
          _lastDrawTime = e.timeStamp;
          _lastDrawPos = e.localPosition;
          // (Im Browser liest [WebPen] Aufsetzen und Abheben direkt – wie
          // beim Finger ist diese Schätzung dort nicht nötig.)
          if (!_drawIsTouch &&
              !WebPen.supported &&
              _drawPageId != null &&
              gap > const Duration(milliseconds: 90) &&
              jump > 6) {
            _holdTimer?.cancel();
            _c.endStroke(scribbleErase: t.scribbleErase);
            _c.beginStroke(
              _drawPageId!,
              InkPoint(local.dx, local.dy, p ?? 0.5),
              t,
              hasPressure: p != null,
            );
            _holdPos = e.localPosition;
            _armHold(t);
            return;
          }
          _c.extendStroke(InkPoint(local.dx, local.dy, p ?? 0.5));
          if ((e.localPosition - _holdPos).distance > 4) {
            _holdPos = e.localPosition;
            _armHold(t);
          }
        case _Mode.lasso:
          _c.extendLasso(local);
        case _Mode.shape:
          _c.extendShapeDrag(
            local,
            constrain: HardwareKeyboard.instance.isShiftPressed,
          );
        case _Mode.laser:
          _c.extendLaser(local);
        case _Mode.rotate:
          final center = _c.selection.currentBounds.center;
          final a0 = (_modeStart - center).direction;
          var a = (local - center).direction - a0;
          // Auf 15°-Schritte einrasten, wenn nah dran.
          const step = math.pi / 12;
          final snapped = (a / step).round() * step;
          if ((a - snapped).abs() < 0.05) a = snapped;
          _c.rotateSelection(a);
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
    if (_touches.length == 1) {
      _swipeLast = e.localPosition;
    } else {
      _swipeStart = null;
    }
    final focal = _focal();
    final span = _span();
    if (!_gestureCommitted) {
      final moved = (focal - _commitFocal).distance > 14;
      final pinched =
          _commitSpan > 0 && span > 0 && (span / _commitSpan - 1).abs() > 0.08;
      if (!moved && !pinched) return;
      // Ab hier folgt die Ansicht – ohne Sprung vom aktuellen Stand aus.
      _gestureCommitted = true;
      _lastFocal = focal;
      _lastSpan = span;
      return;
    }
    _gestureMoved = true;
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
    if (_claimed(e)) return;
    if (!_fromFlutterStylus(e)) _handleUp(e);
  }

  void _handleUp(PointerEvent e) {
    if (_isStylus(e)) _lastStylus = DateTime.now();
    if (e.pointer == _drawPointer) {
      final at = _rulerGuide == null
          ? e.localPosition
          : AccessoryState.project(e.localPosition, _rulerGuide!);
      _rulerGuide = null;
      _finishDrawing(cancel: e is PointerCancelEvent, at: at);
      return;
    }
    _onTouchUp(e);
  }

  /// Schließt den laufenden Strich bzw. die laufende Aktion ab.
  void _finishDrawing({required bool cancel, Offset? at}) {
    {
      _holdTimer?.cancel();
      switch (_mode) {
        case _Mode.erase:
          _c.endErase();
        case _Mode.ink:
          // Abbruch durch den Browser (z. B. Safari beim schnellen Schreiben)
          // verwirft nur Finger-Striche; Stift-Striche bleiben erhalten.
          if (cancel && _drawIsTouch) {
            _c.cancelStroke();
          } else {
            final t = ref.read(toolSettingsProvider);
            final kind = _c.endStroke(scribbleErase: t.scribbleErase);
            if (_c.lastScribbleErased > 0) {
              Haptics.medium();
            } else if (kind != null) {
              Haptics.light();
            }
          }
        case _Mode.lasso:
          if (_c.endLasso()) Haptics.light();
        case _Mode.shape:
          if ((!cancel || !_drawIsTouch) && _c.endShapeDrag()) {
            Haptics.light();
          } else if (cancel) {
            _c.live.clear();
          }
        case _Mode.laser:
          _c.endLaser();
        case _Mode.move:
        case _Mode.resize:
        case _Mode.rotate:
          _c.commitSelectionTransform();
        case _Mode.text:
          if (!cancel && _modeTravel < 10 && at != null) _textTap(at);
      }
      _drawPointer = null;
      _mode = _Mode.ink;
      setState(() {});
    }
  }

  void _onTouchUp(PointerEvent e) {
    if (!_touches.containsKey(e.pointer)) return;
    final wasSingle = _touches.length == 1;
    final velocity = _velocity?.getVelocity().pixelsPerSecond ?? Offset.zero;
    _touches.remove(e.pointer);

    if (_touches.isEmpty) {
      _gestureEnd = DateTime.now();
      // Wischen mit einem Finger blättert, solange nicht gezoomt ist.
      final start = _swipeStart;
      _swipeStart = null;
      if (wasSingle && start != null && _tapMaxFingers == 1) {
        final d = _swipeLast - start;
        final notZoomed = _scale <= _fitScale * 1.02;
        if (notZoomed && d.dx.abs() > 80 && d.dx.abs() > d.dy.abs() * 1.5) {
          Haptics.selection();
          d.dx < 0 ? nextPage() : previousPage();
          return;
        }
      }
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
      if (t.readOnly) {
        // Nur lesen: Tippen tut nichts.
      } else if (t.tool == EditorTool.text) {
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
    final targetScale = _fitScale;
    final savedScale = _scale, savedOffset = _offset;
    _scale = targetScale;
    _clamp();
    final target = _offset;
    _scale = savedScale;
    _offset = savedOffset;
    _userZoomed = false;
    _animateTo(targetScale, target);
  }

  // ---------------------------------------------------------- Auswahl-Menü

  Widget? _selectionMenu() {
    final sel = _c.selection;
    if (sel.isEmpty ||
        _mode == _Mode.move ||
        _mode == _Mode.resize ||
        _mode == _Mode.rotate) {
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
    // Platz für den Dreh-Griff über der Auswahl lassen.
    final gap = 16 + SelectionPainter.rotateHandleGap * _scale;
    final above = screen.top - menuH - gap > widget.topInset;
    final top = above
        ? screen.top - menuH - gap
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
            // Drehung / Split View: Seite neu einpassen.
            _fitView();
          } else {
            final centerWorld = (old.center(Offset.zero) - _offset) / _scale;
            _scale = _scale.clamp(_minScale, _maxScale);
            _offset = size.center(Offset.zero) - centerWorld * _scale;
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
          if (r.isEmpty || !r.overlaps(visible)) continue;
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
        // Rahmen der Zoom-Ansicht
        children.add(
          ListenableBuilder(
            key: const ValueKey('zoom-region'),
            listenable: AccessoryState.instance,
            builder: (context, _) {
              final s = AccessoryState.instance;
              final idx = s.zoomOpen
                  ? _c.pages.indexWhere((p) => p.id == s.zoomPageId)
                  : -1;
              if (idx < 0 || idx >= _pageRects.length) {
                return const Positioned(
                  left: 0,
                  top: 0,
                  child: SizedBox.shrink(),
                );
              }
              final meta = _c.pages[idx];
              final r = s
                  .zoomRegion(meta.id, Size(meta.width, meta.height))
                  .shift(_pageRects[idx].topLeft);
              return Positioned.fromRect(
                rect: r,
                child: ZoomRegionBox(
                  scale: _scale,
                  onMove: (d) => s.setZoomRect(
                    s
                        .zoomRegion(meta.id, Size(meta.width, meta.height))
                        .shift(d),
                  ),
                ),
              );
            },
          ),
        );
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
          key: _listenerKey,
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
            // Nur Finger (und Maus): Doppeltippen mit dem Stift oder der
            // aufliegenden Hand beim Schreiben zoomt nicht.
            supportedDevices: const {
              PointerDeviceKind.touch,
              PointerDeviceKind.mouse,
            },
            onDoubleTap: () {
              if (_stylusRecent || _drawPointer != null) return;
              resetZoom();
            },
            child: ClipRect(
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    top: 0,
                    child: AnimatedBuilder(
                      animation: _pageAnim,
                      builder: (context, child) {
                        final t = Curves.easeOutCubic.transform(
                          _pageAnim.value,
                        );
                        return Opacity(
                          opacity: 0.35 + 0.65 * t,
                          child: Transform.translate(
                            offset: Offset(_pageDir * 48 * (1 - t), 0),
                            child: child,
                          ),
                        );
                      },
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
