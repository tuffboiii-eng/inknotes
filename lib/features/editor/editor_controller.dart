import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../data/database.dart';
import '../../data/library_repository.dart';
import '../paper/paper_painter.dart';
import '../pdf/pdf_service.dart';
import 'elements/page_element.dart';
import 'ink/eraser.dart';
import 'ink/shape_recognizer.dart';
import 'ink/stroke.dart';
import 'ink/stroke_renderer.dart';
import 'tool_settings.dart';

const _uuid = Uuid();

/// Suchtreffer zum Hervorheben; [activeRect] auf [activePage] ist der gerade
/// gewählte Treffer.
class SearchHighlights {
  const SearchHighlights({
    this.byPage = const {},
    this.activePage,
    this.activeRect,
  });
  final Map<String, List<Rect>> byPage;
  final String? activePage;
  final Rect? activeRect;
}

/// Inhalt einer Seite: Tinte (mit zwischengespeichertem Bild) und Elemente
/// (Textboxen, Bilder).
///
/// Die Picture wird nur neu aufgenommen, wenn sich die Striche ändern. Ein
/// neuer Stift-Strich wird inkrementell angehängt (alte Picture + neuer Pfad),
/// so bleibt das Schreiben auch auf vollen Seiten flüssig.
class PageInk extends ChangeNotifier {
  PageInk(this.meta);

  PageMeta meta;
  List<Stroke> _strokes = const [];
  List<PageElement> _elements = const [];
  bool loaded = false;
  ui.Picture? _picture;

  /// Striche/Elemente, die gerade ausgewählt sind bzw. bearbeitet werden –
  /// sie zeichnet die Auswahl-Ebene, nicht diese Ebene.
  Set<Stroke> _hiddenStrokes = const {};
  Set<String> hiddenElements = const {};

  List<Stroke> get strokes => _strokes;
  List<PageElement> get elements => _elements;

  ui.Picture get picture => _picture ??= _record(_strokes);

  ui.Picture _record(List<Stroke> strokes) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    paintStrokes(
      canvas,
      _hiddenStrokes.isEmpty
          ? strokes
          : strokes.where((s) => !_hiddenStrokes.contains(s)),
      pageRect: Offset.zero & Size(meta.width, meta.height),
    );
    return recorder.endRecording();
  }

  /// Alle Striche (inklusive ausgewählter) – für Vorschaubilder.
  ui.Picture? _fullPicture;
  ui.Picture get fullPicture {
    if (_hiddenStrokes.isEmpty) return picture;
    return _fullPicture ??= () {
      final recorder = ui.PictureRecorder();
      paintStrokes(
        Canvas(recorder),
        _strokes,
        pageRect: Offset.zero & Size(meta.width, meta.height),
      );
      return recorder.endRecording();
    }();
  }

  void setStrokes(List<Stroke> strokes) {
    _strokes = strokes;
    _picture = null;
    _fullPicture = null;
    notifyListeners();
  }

  void setElements(List<PageElement> elements) {
    _elements = elements;
    notifyListeners();
  }

  void setContent(List<Stroke> strokes, List<PageElement> elements) {
    _elements = elements;
    setStrokes(strokes);
  }

  void setHidden(Set<Stroke> strokes, Set<String> elements) {
    _hiddenStrokes = strokes;
    hiddenElements = elements;
    _picture = null;
    _fullPicture = null;
    notifyListeners();
  }

  void append(Stroke s) {
    final old = _picture;
    _strokes = [..._strokes, s];
    _fullPicture = null;
    if (old != null && s.tool != InkTool.highlighter) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..drawPicture(old);
      paintStrokes(canvas, [s]);
      _picture = recorder.endRecording();
    } else {
      // Textmarker liegen unter der Tinte → komplett neu aufnehmen.
      _picture = null;
    }
    notifyListeners();
  }
}

/// Der gerade entstehende Strich, der Radierer-Cursor bzw. die Lasso-Linie.
/// Wird bei jeder Stiftbewegung aktualisiert; nur diese Ebene zeichnet neu.
class LiveInk extends ChangeNotifier {
  String? pageId;
  Stroke? stroke;
  Offset? eraserCenter;
  double eraserRadius = 0;
  List<Offset>? lasso;

  void update() => notifyListeners();

  void clear() {
    pageId = null;
    stroke = null;
    eraserCenter = null;
    lasso = null;
    notifyListeners();
  }
}

/// Aktuelle Lasso-Auswahl (immer auf genau einer Seite).
class Selection extends ChangeNotifier {
  String? pageId;
  List<Stroke> strokes = const [];
  List<PageElement> elements = const [];

  /// Begrenzung vor der laufenden Verschiebung/Skalierung.
  Rect bounds = Rect.zero;

  /// Laufende Verschiebung bzw. Skalierung (um [bounds].topLeft).
  Offset delta = Offset.zero;
  double scale = 1;

  bool get isEmpty => pageId == null;
  bool get isNotEmpty => pageId != null;

  /// Begrenzung inklusive laufender Änderung.
  Rect get currentBounds => Rect.fromLTWH(
    bounds.left + delta.dx,
    bounds.top + delta.dy,
    bounds.width * scale,
    bounds.height * scale,
  );

  /// Ein einzelnes Textfeld ist ausgewählt.
  TextElement? get singleText =>
      strokes.isEmpty && elements.length == 1 && elements.first is TextElement
      ? elements.first as TextElement
      : null;

  void update() => notifyListeners();
}

/// Einfaches Änderungssignal.
class Signal extends ChangeNotifier {
  void ping() => notifyListeners();
}

/// Laufende Bearbeitung einer Textbox.
class TextEditing {
  TextEditing(this.pageId, this.elementId, this.before);
  final String pageId;
  final String elementId;
  final List<PageElement> before;
}

class _Edit {
  _Edit(
    this.pageId,
    this.before,
    this.after, {
    required this.elementsBefore,
    required this.elementsAfter,
  });
  final String pageId;
  final List<Stroke> before;
  final List<Stroke> after;
  final List<PageElement> elementsBefore;
  final List<PageElement> elementsAfter;
}

class _Clip {
  _Clip(this.strokes, this.elements);
  final List<Stroke> strokes;
  final List<PageElement> elements;
}

/// Zustand eines geöffneten Notizbuchs: Seiten, Tinte, Elemente, Auswahl,
/// Undo/Redo, Speichern.
class EditorController extends ChangeNotifier {
  EditorController({required this.notebookId, required this.repo})
    : pdfCache = PdfPageCache(repo) {
    _sub = repo.watchPageMeta(notebookId).listen(_onPages);
  }

  /// Gerasterte PDF-Seiten (Hintergründe importierter PDFs).
  final PdfPageCache pdfCache;

  final String notebookId;
  final LibraryRepository repo;
  final live = LiveInk();
  final selection = Selection();

  /// Benachrichtigt, sobald ein Bild fertig geladen ist.
  final images = Signal();

  /// Markierte Suchtreffer (Seitenkoordinaten je Seite).
  final searchHighlights = ValueNotifier(const SearchHighlights());

  /// Umschlag des Notizbuchs (für Deckblatt-Seiten).
  CoverStyle? _cover;
  CoverStyle? get cover => _cover;
  void updateCover(CoverStyle style) {
    if (style == _cover) return;
    _cover = style;
    if (!_disposed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed) notifyListeners();
      });
    }
  }

  late final StreamSubscription<List<PageMeta>> _sub;
  List<PageMeta> pages = const [];
  bool pagesLoaded = false;
  final Map<String, PageInk> _inks = {};

  final List<_Edit> _undo = [];
  final List<_Edit> _redo = [];
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  final Set<String> _dirty = {};
  Timer? _saveTimer;
  bool _disposed = false;

  void _onPages(List<PageMeta> metas) {
    pages = metas;
    pagesLoaded = true;
    for (final m in metas) {
      final ink = _inks[m.id];
      if (ink == null) {
        _inks[m.id] = PageInk(m);
      } else {
        ink.meta = m;
      }
    }
    if (selection.isNotEmpty && !metas.any((m) => m.id == selection.pageId)) {
      _resetSelection();
    }
    notifyListeners();
  }

  PageInk ink(String pageId) => _inks[pageId]!;
  PageMeta? meta(String pageId) {
    for (final p in pages) {
      if (p.id == pageId) return p;
    }
    return null;
  }

  /// Lädt Striche und Elemente einer Seite, sobald sie sichtbar wird.
  Future<void> ensureLoaded(String pageId) async {
    final ink = _inks[pageId];
    if (ink == null || ink.loaded) return;
    ink.loaded = true;
    final (bytes, elements) = await repo.loadPageContent(pageId);
    if (_disposed) return;
    ink.setContent(decodeStrokes(bytes), decodeElements(elements));
  }

  // ---------------------------------------------------------------- Bilder

  final Map<String, ui.Image> _images = {};
  final Set<String> _loadingImages = {};

  /// Bild eines Elements (lädt es beim ersten Zugriff im Hintergrund).
  ui.Image? image(String assetId) {
    final img = _images[assetId];
    if (img != null) return img;
    if (_loadingImages.add(assetId)) _loadImage(assetId);
    return null;
  }

  Future<void> _loadImage(String assetId) async {
    final bytes = await repo.loadAsset(notebookId, assetId);
    if (bytes == null || _disposed) return;
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (_disposed) {
        frame.image.dispose();
        return;
      }
      _images[assetId] = frame.image;
      images.ping();
    } catch (e) {
      debugPrint('Bild $assetId nicht lesbar: $e');
    }
  }

  /// Alle Bilder, die in [elements] vorkommen (für den Export).
  Future<Map<String, ui.Image>> imagesFor(List<PageElement> elements) async {
    final out = <String, ui.Image>{};
    for (final e in elements) {
      if (e is! ImageElement) continue;
      if (!_images.containsKey(e.assetId)) {
        _loadingImages.add(e.assetId);
        await _loadImage(e.assetId);
      }
      final img = _images[e.assetId];
      if (img != null) out[e.assetId] = img;
    }
    return out;
  }

  /// Fügt ein Bild mittig in die Seite ein und wählt es aus.
  Future<bool> insertImage(String pageId, Uint8List bytes) async {
    final ink = _inks[pageId];
    final m = meta(pageId);
    if (ink == null || m == null) return false;
    await ensureLoaded(pageId);
    ui.Image img;
    Uint8List stored = bytes;
    String mime = 'image/png';
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      img = (await codec.getNextFrame()).image;
      // Sehr große Fotos verkleinern (Speicher auf dem iPad schonen).
      const maxSide = 2200;
      if (img.width > maxSide || img.height > maxSide) {
        final f = maxSide / (img.width > img.height ? img.width : img.height);
        final small = await ui.instantiateImageCodec(
          bytes,
          targetWidth: (img.width * f).round(),
          targetHeight: (img.height * f).round(),
        );
        img.dispose();
        img = (await small.getNextFrame()).image;
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        if (png != null) stored = png.buffer.asUint8List();
      } else if (_isJpeg(bytes)) {
        mime = 'image/jpeg';
      } else if (!_isPng(bytes)) {
        // HEIC, GIF, WebP … → als PNG speichern (überall lesbar).
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        if (png != null) stored = png.buffer.asUint8List();
      }
    } catch (e) {
      debugPrint('Bild nicht lesbar: $e');
      return false;
    }
    final assetId = await repo.addAsset(notebookId, stored, mime: mime);
    _images[assetId] = img;
    final maxW = m.width * 0.6, maxH = m.height * 0.5;
    var w = img.width.toDouble(), h = img.height.toDouble();
    final f = [maxW / w, maxH / h, 1.0].reduce((a, b) => a < b ? a : b);
    w *= f;
    h *= f;
    final el = ImageElement(
      id: _uuid.v4(),
      rect: Rect.fromLTWH((m.width - w) / 2, (m.height - h) / 2, w, h),
      assetId: assetId,
    );
    final before = ink.elements;
    ink.setElements([...before, el]);
    _pushEdit(pageId, ink.strokes, ink.strokes, before, ink.elements);
    select(pageId, const [], [el]);
    return true;
  }

  static bool _isPng(Uint8List b) =>
      b.length > 4 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E;

  static bool _isJpeg(Uint8List b) =>
      b.length > 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF;

  // ------------------------------------------------------------- Zeichnen

  Stroke? _active;
  List<InkPoint>? _activePoints;

  void beginStroke(
    String pageId,
    InkPoint p,
    ToolSettings t, {
    required bool hasPressure,
  }) {
    final highlighter = t.tool == EditorTool.highlighter;
    final shape = t.tool == EditorTool.shape;
    _activePoints = [p];
    _active = Stroke(
      tool: highlighter
          ? InkTool.highlighter
          : (shape ? InkTool.shape : InkTool.pen),
      penType: shape ? PenType.ballpoint : t.penType,
      color: highlighter ? t.highlighterColor : t.penColor,
      width: highlighter ? t.highlighterWidth : t.penWidth,
      points: _activePoints!,
      hasPressure: hasPressure && !highlighter && !shape,
    );
    live
      ..pageId = pageId
      ..stroke = _active
      ..update();
  }

  void extendStroke(InkPoint p) {
    final pts = _activePoints;
    if (pts == null) return;
    // Doppelte Punkte (z. B. bei ruhender Hand) überspringen.
    final last = pts.last;
    if ((last.x - p.x).abs() < 0.05 && (last.y - p.y).abs() < 0.05) return;
    pts.add(p);
    live.update();
  }

  /// Schließt den Strich ab. Liefert bei Formen die erkannte Form.
  ShapeKind? endStroke() {
    final s = _active;
    final pageId = live.pageId;
    _active = null;
    _activePoints = null;
    live.clear();
    if (s == null || pageId == null) return null;
    final ink = _inks[pageId];
    if (ink == null) return null;
    var stroke = s.withPoints(List.unmodifiable(s.points));
    ShapeKind? kind;
    if (s.tool == InkTool.shape) {
      final shape = recognizeShape([for (final p in s.points) p.offset]);
      if (shape != null) {
        kind = shape.kind;
        stroke = s.withPoints(
          List.unmodifiable([
            for (final o in shape.points) InkPoint(o.dx, o.dy, 0.5),
          ]),
        );
      }
    }
    final before = ink.strokes;
    ink.append(stroke);
    _pushEdit(pageId, before, ink.strokes, ink.elements, ink.elements);
    return kind;
  }

  /// Bricht den laufenden Strich ab (z. B. wenn ein zweiter Finger zoomt).
  void cancelStroke() {
    _active = null;
    _activePoints = null;
    live.clear();
  }

  // ------------------------------------------------------------- Radieren

  List<Stroke>? _eraseBefore;
  String? _erasePage;
  Offset? _eraseLast;

  void beginErase(String pageId, Offset p, ToolSettings t) {
    final ink = _inks[pageId];
    if (ink == null) return;
    _erasePage = pageId;
    _eraseBefore = ink.strokes;
    _eraseLast = p;
    live
      ..pageId = pageId
      ..eraserCenter = p
      ..eraserRadius = t.eraserRadius;
    eraseTo(p, t);
  }

  void eraseTo(Offset p, ToolSettings t) {
    final pageId = _erasePage;
    if (pageId == null) return;
    final ink = _inks[pageId]!;
    final from = _eraseLast ?? p;
    final r = t.eraserRadius;
    final result = t.eraserMode == EraserMode.stroke
        ? eraseWholeStrokes(ink.strokes, from, p, r)
        : erasePartial(ink.strokes, from, p, r);
    if (result != null) ink.setStrokes(result);
    _eraseLast = p;
    live
      ..eraserCenter = p
      ..update();
  }

  void endErase() {
    final pageId = _erasePage;
    final before = _eraseBefore;
    _erasePage = null;
    _eraseBefore = null;
    _eraseLast = null;
    live.clear();
    if (pageId == null || before == null) return;
    final ink = _inks[pageId]!;
    final after = ink.strokes;
    if (!identical(before, after)) {
      _pushEdit(pageId, before, after, ink.elements, ink.elements);
    }
  }

  // ---------------------------------------------------------------- Lasso

  void beginLasso(String pageId, Offset p) {
    clearSelection();
    live
      ..pageId = pageId
      ..lasso = [p]
      ..update();
  }

  void extendLasso(Offset p) {
    final l = live.lasso;
    if (l == null) return;
    if ((l.last - p).distance < 1.5) return;
    l.add(p);
    live.update();
  }

  /// Schließt das Lasso; liefert true, wenn etwas ausgewählt wurde.
  bool endLasso() {
    final poly = live.lasso;
    final pageId = live.pageId;
    live.clear();
    if (poly == null || pageId == null || poly.length < 3) return false;
    final ink = _inks[pageId];
    if (ink == null) return false;
    final path = Path()..addPolygon(poly, true);
    final strokes = <Stroke>[];
    for (final s in ink.strokes) {
      if (!path.getBounds().overlaps(s.bounds)) continue;
      var inside = 0;
      final step = (s.points.length / 24).ceil().clamp(1, 1 << 30);
      var n = 0;
      for (var i = 0; i < s.points.length; i += step) {
        n++;
        if (path.contains(s.points[i].offset)) inside++;
      }
      if (n > 0 && inside / n >= 0.6) strokes.add(s);
    }
    final elements = [
      for (final e in ink.elements)
        if (path.contains(e.rect.center)) e,
    ];
    if (strokes.isEmpty && elements.isEmpty) return false;
    select(pageId, strokes, elements);
    return true;
  }

  void select(String pageId, List<Stroke> strokes, List<PageElement> elements) {
    if (selection.isNotEmpty && selection.pageId != pageId) clearSelection();
    final ink = _inks[pageId];
    if (ink == null) return;
    selection
      ..pageId = pageId
      ..strokes = strokes
      ..elements = elements
      ..delta = Offset.zero
      ..scale = 1
      ..bounds = _boundsOf(strokes, elements);
    ink.setHidden(strokes.toSet(), {for (final e in elements) e.id});
    selection.update();
    notifyListeners();
  }

  Rect _boundsOf(List<Stroke> strokes, List<PageElement> elements) {
    Rect? r;
    for (final s in strokes) {
      r = r == null ? s.bounds : r.expandToInclude(s.bounds);
    }
    for (final e in elements) {
      r = r == null ? e.rect : r.expandToInclude(e.rect);
    }
    return r ?? Rect.zero;
  }

  void _resetSelection() {
    final pageId = selection.pageId;
    selection
      ..pageId = null
      ..strokes = const []
      ..elements = const []
      ..delta = Offset.zero
      ..scale = 1;
    if (pageId != null) _inks[pageId]?.setHidden(const {}, const {});
    selection.update();
  }

  void clearSelection() {
    if (selection.isEmpty) return;
    _resetSelection();
    notifyListeners();
  }

  /// Laufendes Verschieben.
  void moveSelection(Offset delta) {
    selection.delta = delta;
    selection.update();
  }

  /// Laufendes Skalieren (um die linke obere Ecke).
  void scaleSelection(double f) {
    final b = selection.bounds;
    final minF = 12 / (b.shortestSide == 0 ? 12 : b.shortestSide);
    selection.scale = f.clamp(minF, 20);
    selection.update();
  }

  /// Übernimmt Verschiebung/Skalierung in die Seite (ein Widerrufen-Schritt).
  void commitSelectionTransform() {
    final pageId = selection.pageId;
    if (pageId == null) return;
    final d = selection.delta, f = selection.scale;
    if (d == Offset.zero && f == 1) return;
    final anchor = selection.bounds.topLeft;
    Stroke ts(Stroke s) {
      var r = s;
      if (f != 1) r = r.scaled(anchor, f);
      if (d != Offset.zero) r = r.translated(d);
      return r;
    }

    PageElement te(PageElement e) {
      var r = e;
      if (f != 1) r = r.scaled(anchor, f);
      if (d != Offset.zero) r = r.translated(d);
      return r;
    }

    _replaceSelected(pageId, ts, te);
  }

  void _replaceSelected(
    String pageId,
    Stroke Function(Stroke) ts,
    PageElement Function(PageElement) te,
  ) {
    final ink = _inks[pageId]!;
    final selStrokes = selection.strokes.toSet();
    final selIds = {for (final e in selection.elements) e.id};
    final newStrokes = <Stroke>[];
    final strokes = [
      for (final s in ink.strokes)
        if (selStrokes.contains(s))
          () {
            final n = ts(s);
            newStrokes.add(n);
            return n;
          }()
        else
          s,
    ];
    final newElements = <PageElement>[];
    final elements = [
      for (final e in ink.elements)
        if (selIds.contains(e.id))
          () {
            final n = te(e);
            newElements.add(n);
            return n;
          }()
        else
          e,
    ];
    final sb = ink.strokes, eb = ink.elements;
    ink.setContent(strokes, elements);
    _pushEdit(pageId, sb, strokes, eb, elements);
    select(pageId, newStrokes, newElements);
  }

  void recolorSelection(int color) {
    final pageId = selection.pageId;
    if (pageId == null) return;
    _replaceSelected(
      pageId,
      (s) => s.withColor(color),
      (e) => e is TextElement ? e.copyWith(color: color) : e,
    );
  }

  void deleteSelection() {
    final pageId = selection.pageId;
    if (pageId == null) return;
    final ink = _inks[pageId]!;
    final selStrokes = selection.strokes.toSet();
    final selIds = {for (final e in selection.elements) e.id};
    final sb = ink.strokes, eb = ink.elements;
    final strokes = [
      for (final s in sb)
        if (!selStrokes.contains(s)) s,
    ];
    final elements = [
      for (final e in eb)
        if (!selIds.contains(e.id)) e,
    ];
    _resetSelection();
    ink.setContent(strokes, elements);
    _pushEdit(pageId, sb, strokes, eb, elements);
  }

  _Clip? _clipboard;
  bool get hasClipboard => _clipboard != null;

  void copySelection() {
    if (selection.isEmpty) return;
    _clipboard = _Clip(selection.strokes, selection.elements);
    notifyListeners();
  }

  void cutSelection() {
    copySelection();
    deleteSelection();
  }

  /// Fügt die Zwischenablage ein (leicht versetzt) und wählt sie aus.
  void paste(String pageId, {Offset offset = const Offset(24, 24)}) {
    final clip = _clipboard;
    final ink = _inks[pageId];
    if (clip == null || ink == null) return;
    final strokes = [for (final s in clip.strokes) s.translated(offset)];
    final elements = [
      for (final e in clip.elements) _withNewId(e.translated(offset)),
    ];
    final sb = ink.strokes, eb = ink.elements;
    ink.setContent([...sb, ...strokes], [...eb, ...elements]);
    _pushEdit(pageId, sb, ink.strokes, eb, ink.elements);
    select(pageId, strokes, elements);
  }

  void duplicateSelection() {
    final pageId = selection.pageId;
    if (pageId == null) return;
    final clip = _clipboard;
    copySelection();
    paste(pageId);
    _clipboard = clip ?? _clipboard;
  }

  PageElement _withNewId(PageElement e) => switch (e) {
    TextElement() => TextElement(
      id: _uuid.v4(),
      rect: e.rect,
      text: e.text,
      fontSize: e.fontSize,
      color: e.color,
      bold: e.bold,
    ),
    ImageElement() => ImageElement(
      id: _uuid.v4(),
      rect: e.rect,
      assetId: e.assetId,
    ),
  };

  // ------------------------------------------------------------------ Text

  TextEditing? editing;

  /// Textbox an der Stelle [p] oder null.
  TextElement? textAt(String pageId, Offset p) {
    final ink = _inks[pageId];
    if (ink == null) return null;
    for (final e in ink.elements.reversed) {
      if (e is TextElement && e.rect.inflate(6).contains(p)) return e;
    }
    return null;
  }

  /// Beginnt die Bearbeitung einer vorhandenen oder neuen Textbox.
  TextElement startText(String pageId, Offset p, ToolSettings t) {
    clearSelection();
    final ink = _inks[pageId]!;
    final existing = textAt(pageId, p);
    final before = ink.elements;
    TextElement el;
    if (existing != null) {
      el = existing;
    } else {
      final m = meta(pageId)!;
      final w = (m.width - p.dx - 24).clamp(120.0, 340.0);
      final x = (p.dx).clamp(8.0, m.width - w - 8);
      el = TextElement(
        id: _uuid.v4(),
        rect: Rect.fromLTWH(x, p.dy - t.textSize * 0.65, w, t.textSize * 1.3),
        text: '',
        fontSize: t.textSize,
        color: t.penColor,
        bold: t.textBold,
      );
      ink.setElements([...before, el]);
    }
    editing = TextEditing(pageId, el.id, before);
    ink.setHidden(const {}, {el.id});
    notifyListeners();
    return el;
  }

  TextElement? get editingElement {
    final e = editing;
    if (e == null) return null;
    for (final el in _inks[e.pageId]?.elements ?? const <PageElement>[]) {
      if (el.id == e.elementId && el is TextElement) return el;
    }
    return null;
  }

  /// Aktualisiert die Textbox während des Tippens (ohne Widerrufen-Schritt).
  void updateEditingText({
    String? text,
    double? fontSize,
    int? color,
    bool? bold,
  }) {
    final e = editing;
    final el = editingElement;
    if (e == null || el == null) return;
    var n = el.copyWith(
      text: text,
      fontSize: fontSize,
      color: color,
      bold: bold,
    );
    n = n.copyWith(
      rect: Rect.fromLTWH(
        n.rect.left,
        n.rect.top,
        n.rect.width,
        n.measureHeight(),
      ),
    );
    final ink = _inks[e.pageId]!;
    ink.setElements([for (final x in ink.elements) x.id == n.id ? n : x]);
    notifyListeners();
  }

  /// Beendet die Textbearbeitung; leere Textboxen werden entfernt.
  void endText() {
    final e = editing;
    if (e == null) return;
    editing = null;
    final ink = _inks[e.pageId];
    if (ink == null) return;
    final el =
        editingElement ??
        ink.elements
            .whereType<TextElement>()
            .where((x) => x.id == e.elementId)
            .firstOrNull;
    var elements = ink.elements;
    if (el != null && el.text.trim().isEmpty) {
      elements = [
        for (final x in elements)
          if (x.id != el.id) x,
      ];
    }
    ink.setHidden(const {}, const {});
    ink.setElements(elements);
    final changed =
        elements.length != e.before.length ||
        !_sameElements(elements, e.before);
    if (changed) {
      _pushEdit(e.pageId, ink.strokes, ink.strokes, e.before, elements);
    } else {
      notifyListeners();
    }
  }

  bool _sameElements(List<PageElement> a, List<PageElement> b) {
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  // ------------------------------------------------------------ Undo/Redo

  void _pushEdit(
    String pageId,
    List<Stroke> before,
    List<Stroke> after,
    List<PageElement> elementsBefore,
    List<PageElement> elementsAfter,
  ) {
    _undo.add(
      _Edit(
        pageId,
        before,
        after,
        elementsBefore: elementsBefore,
        elementsAfter: elementsAfter,
      ),
    );
    if (_undo.length > 200) _undo.removeAt(0);
    _redo.clear();
    _markDirty(pageId);
    notifyListeners();
  }

  void undo() {
    if (editing != null) endText();
    if (_undo.isEmpty) return;
    _resetSelection();
    final e = _undo.removeLast();
    _redo.add(e);
    _inks[e.pageId]?.setContent(e.before, e.elementsBefore);
    _markDirty(e.pageId);
    notifyListeners();
  }

  void redo() {
    if (_redo.isEmpty) return;
    _resetSelection();
    final e = _redo.removeLast();
    _undo.add(e);
    _inks[e.pageId]?.setContent(e.after, e.elementsAfter);
    _markDirty(e.pageId);
    notifyListeners();
  }

  // ------------------------------------------------------------ Speichern

  void _markDirty(String pageId) {
    _dirty.add(pageId);
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 700), flush);
  }

  /// Schreibt geänderte Seiten in die Datenbank.
  Future<void> flush() async {
    _saveTimer?.cancel();
    if (_dirty.isEmpty) return;
    final ids = _dirty.toList();
    _dirty.clear();
    for (final id in ids) {
      final ink = _inks[id];
      if (ink == null || !ink.loaded) continue;
      await repo.savePageContent(
        id,
        encodeStrokes(ink.strokes),
        encodeElements(ink.elements),
      );
    }
    await repo.touchNotebook(notebookId);
  }

  Future<void> addPage() => repo.addPage(notebookId);

  // -------------------------------------------------------- Seiten-Aktionen

  Future<String> insertPage(int index, {String? likePageId}) async {
    await flush();
    return repo.insertPage(notebookId, index: index, likePageId: likePageId);
  }

  Future<String> duplicatePage(String pageId) async {
    await flush();
    return repo.duplicatePage(pageId);
  }

  /// Löscht eine Seite; liefert die gelöschte Seite für „Widerrufen“
  /// (oder null, wenn es die letzte Seite war).
  Future<NotePage?> deletePage(String pageId) async {
    if (selection.pageId == pageId) clearSelection();
    if (editing?.pageId == pageId) endText();
    await flush();
    final page = await repo.getPage(pageId);
    final ok = await repo.deletePage(pageId);
    if (!ok) return null;
    _undo.removeWhere((e) => e.pageId == pageId);
    _redo.removeWhere((e) => e.pageId == pageId);
    notifyListeners();
    return page;
  }

  Future<void> restorePage(NotePage page) async {
    await repo.restorePage(page);
    final ink = _inks[page.id];
    if (ink != null) ink.loaded = false;
  }

  Future<void> reorder(int from, int to) async {
    final ids = [for (final p in pages) p.id];
    final id = ids.removeAt(from);
    ids.insert(to.clamp(0, ids.length), id);
    // Sofort lokal umsortieren, damit die Animation nicht springt.
    final byId = {for (final p in pages) p.id: p};
    pages = [for (final i in ids) byId[i]!];
    notifyListeners();
    await repo.reorderPages(notebookId, ids);
  }

  /// Alle Seiten mit aktuellem Inhalt (für den Export).
  Future<List<NotePage>> pagesForExport() async {
    if (editing != null) endText();
    await flush();
    return repo.getPages(notebookId);
  }

  @override
  void dispose() {
    _disposed = true;
    if (editing != null) endText();
    flush();
    _sub.cancel();
    live.dispose();
    selection.dispose();
    images.dispose();
    searchHighlights.dispose();
    for (final i in _inks.values) {
      i.dispose();
    }
    for (final img in _images.values) {
      img.dispose();
    }
    super.dispose();
  }
}
