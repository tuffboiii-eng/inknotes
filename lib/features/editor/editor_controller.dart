import 'dart:async';
import 'dart:math' as math;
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
import 'ink/scribble.dart';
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

  /// Vorschau beim Aufziehen einer Form.
  ShapeElement? shape;

  /// Laserpointer-Spuren (verschwinden nach kurzer Zeit von selbst).
  final List<LaserTrail> laser = [];
  Timer? _laserTimer;

  static const laserHold = Duration(milliseconds: 700);
  static const laserFade = Duration(milliseconds: 500);

  void update() => notifyListeners();

  void clear() {
    pageId = null;
    stroke = null;
    eraserCenter = null;
    lasso = null;
    shape = null;
    notifyListeners();
  }

  /// Hält das Ausblenden der Laserspuren in Gang.
  void tickLaser() {
    _laserTimer ??= Timer.periodic(const Duration(milliseconds: 32), (_) {
      final now = DateTime.now();
      laser.removeWhere(
        (t) =>
            t.ended != null && now.difference(t.ended!) > laserHold + laserFade,
      );
      if (laser.isEmpty) {
        _laserTimer?.cancel();
        _laserTimer = null;
      }
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _laserTimer?.cancel();
    super.dispose();
  }
}

/// Eine Spur des Laserpointers (nur Anzeige, wird nie gespeichert).
class LaserTrail {
  LaserTrail(this.pageId, this.color, double screenSize, {this.scale = 1})
    : size = screenSize / scale;
  final String pageId;
  final int color;

  /// Strichbreite in Seitenkoordinaten (auf dem Bildschirm immer gleich
  /// groß, egal wie weit hineingezoomt ist).
  final double size;

  /// Zoomfaktor beim Start der Spur.
  final double scale;
  final List<Offset> points = [];
  DateTime? ended;

  /// Deckkraft (1 → 0 nach dem Absetzen).
  double get opacity {
    final e = ended;
    if (e == null) return 1;
    final dt = DateTime.now().difference(e) - LiveInk.laserHold;
    if (dt.isNegative) return 1;
    return (1 - dt.inMilliseconds / LiveInk.laserFade.inMilliseconds).clamp(
      0.0,
      1.0,
    );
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

  /// Laufende Drehung (Bogenmaß) um die Mitte von [currentBounds].
  double rotation = 0;

  bool get isEmpty => pageId == null;
  bool get isNotEmpty => pageId != null;

  /// Begrenzung inklusive laufender Änderung.
  Rect get currentBounds => Rect.fromLTWH(
    bounds.left + delta.dx,
    bounds.top + delta.dy,
    bounds.width * scale,
    bounds.height * scale,
  );

  /// Ein einzelnes Bild ist ausgewählt.
  ImageElement? get singleImage =>
      strokes.isEmpty && elements.length == 1 && elements.first is ImageElement
      ? elements.first as ImageElement
      : null;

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
    _straight = highlighter && t.highlighterStraight;
    _snapped = false;
    _lineSnap = false;
    _activePoints = [p];
    final hlAlpha = (t.highlighterOpacity * 255).round().clamp(26, 230);
    _active = Stroke(
      tool: highlighter
          ? InkTool.highlighter
          : (shape ? InkTool.shape : InkTool.pen),
      penType: shape ? PenType.ballpoint : t.penType,
      color: highlighter
          ? (t.highlighterColor & 0xFFFFFF) | (hlAlpha << 24)
          : t.penColor,
      width: highlighter
          ? t.highlighterWidth
          : (shape ? t.shapeWidth : t.penWidth),
      points: _activePoints!,
      hasPressure: hasPressure && !highlighter && !shape,
    );
    live
      ..pageId = pageId
      ..stroke = _active
      ..update();
  }

  bool _straight = false;
  bool _snapped = false;

  /// Nach dem Einrasten zur Linie folgt das Ende dem Stift (Gummiband).
  bool _lineSnap = false;

  void extendStroke(InkPoint p) {
    final pts = _activePoints;
    if (pts == null || _snapped) return;
    if (_straight) {
      // Gerader Textmarker: Anfang → aktueller Punkt (fein unterteilt).
      final a = pts.first;
      var d = Offset(p.x - a.x, p.y - a.y);
      if (_lineSnap && d.distance > 0) {
        // Fast waagerecht/senkrecht/diagonal → exakt einrasten.
        final ang = math.atan2(d.dy, d.dx);
        final snap = (ang / (math.pi / 4)).round() * (math.pi / 4);
        if ((ang - snap).abs() < 0.07) {
          d = Offset(math.cos(snap), math.sin(snap)) * d.distance;
        }
      }
      final n = (d.distance / 4).ceil().clamp(1, 400);
      pts
        ..clear()
        ..addAll([
          for (var i = 0; i <= n; i++)
            InkPoint(a.x + d.dx * i / n, a.y + d.dy * i / n, 0.5),
        ]);
      live.update();
      return;
    }
    // Doppelte Punkte (z. B. bei ruhender Hand) überspringen.
    final last = pts.last;
    if ((last.x - p.x).abs() < 0.05 && (last.y - p.y).abs() < 0.05) return;
    pts.add(p);
    live.update();
  }

  /// Schließt den Strich ab. Liefert bei Formen die erkannte Form.
  /// Anzahl der Striche, die das letzte Wegkritzeln gelöscht hat (0 = der
  /// Strich war kein Kritzeln und wurde normal gespeichert).
  int lastScribbleErased = 0;

  ShapeKind? endStroke({bool scribbleErase = false}) {
    final s = _active;
    final pageId = live.pageId;
    final snapped = _snapped;
    _active = null;
    _activePoints = null;
    lastScribbleErased = 0;
    live.clear();
    if (s == null || pageId == null) return null;
    final ink = _inks[pageId];
    if (ink == null) return null;
    // Wegkritzeln: Zickzack über Geschriebenem löscht es (widerrufbar).
    if (scribbleErase &&
        !snapped &&
        s.tool == InkTool.pen &&
        isScribble([for (final p in s.points) p.offset])) {
      final hits = strokesUnderScribble(s, ink.strokes).toSet();
      if (hits.isNotEmpty) {
        final before = ink.strokes;
        ink.setStrokes([
          for (final x in before)
            if (!hits.contains(x)) x,
        ]);
        _pushEdit(pageId, before, ink.strokes, ink.elements, ink.elements);
        lastScribbleErased = hits.length;
        return null;
      }
    }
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

  /// Stift wird am Ende gehalten: den Strich in eine saubere Form umwandeln.
  /// Liefert die erkannte Form (oder null, wenn nichts erkannt wurde).
  ShapeKind? snapActiveStroke() {
    final s = _active;
    final pts = _activePoints;
    if (s == null || pts == null || _snapped || _lineSnap || pts.length < 6) {
      return null;
    }
    if (s.tool == InkTool.highlighter) return null;
    // Kleine Striche (Buchstaben beim Schreiben) nie in Formen umwandeln.
    final b = Rect.fromPoints(pts.first.offset, pts.first.offset);
    var box = b;
    for (final p in pts) {
      box = box.expandToInclude(Rect.fromCircle(center: p.offset, radius: 0));
    }
    if (box.longestSide < 28) return null;
    var shape = recognizeShape([for (final p in pts) p.offset]);
    // Keine Form erkannt, aber ein offener Strich: wird zur geraden Linie.
    if (shape == null) {
      final a = pts.first.offset, b = pts.last.offset;
      var len = 0.0;
      for (var i = 1; i < pts.length; i++) {
        len += (pts[i].offset - pts[i - 1].offset).distance;
      }
      if ((b - a).distance < math.max(24, len * 0.3)) return null;
      shape = RecognizedShape(ShapeKind.line, [a, b]);
    }
    final line = shape.kind == ShapeKind.line;
    if (line) {
      // Gerade Linie; das Ende folgt beim Weiterziehen dem Stift.
      _lineSnap = true;
      _straight = true;
    } else {
      _snapped = true;
    }
    final points = [for (final o in shape.points) InkPoint(o.dx, o.dy, 0.5)];
    _activePoints = points;
    _active = Stroke(
      tool: InkTool.shape,
      penType: PenType.ballpoint,
      color: s.color,
      width: s.width,
      points: points,
      hasPressure: false,
    );
    live
      ..stroke = _active
      ..update();
    return shape.kind;
  }

  // ----------------------------------------------------------- Formen

  Offset? _shapeStart;
  ShapeTool? _shapeKind;
  ToolSettings? _shapeSettings;

  /// Beginnt das Aufziehen einer Form (Linie, Pfeil, Rechteck …).
  void beginShapeDrag(String pageId, Offset p, ToolSettings t) {
    _shapeStart = p;
    _shapeKind = t.shapeTool;
    _shapeSettings = t;
    live
      ..pageId = pageId
      ..shape = null
      ..update();
  }

  /// [constrain]: Linien auf 45° einrasten, Rechtecke/Ellipsen gleichseitig.
  void extendShapeDrag(Offset p, {bool constrain = false}) {
    final a = _shapeStart, kind = _shapeKind, t = _shapeSettings;
    if (a == null || kind == null || t == null) return;
    var b = p;
    final line = kind == ShapeTool.line || kind == ShapeTool.arrow;
    if (line) {
      // Fast waagerecht/senkrecht/diagonal → einrasten.
      final d = b - a;
      final ang = math.atan2(d.dy, d.dx);
      final snapped = (ang / (math.pi / 4)).round() * (math.pi / 4);
      if (constrain || (ang - snapped).abs() < 0.07) {
        b = a + Offset(math.cos(snapped), math.sin(snapped)) * d.distance;
      }
    } else if (constrain) {
      final d = b - a;
      final m = math.max(d.dx.abs(), d.dy.abs());
      b = a + Offset(d.dx.sign * m, d.dy.sign * m);
    }
    live
      ..shape = line
          ? ShapeElement.line(
              id: 'live',
              kind: kind,
              a: a,
              b: b,
              color: t.penColor,
              width: t.shapeWidth,
            )
          : ShapeElement(
              id: 'live',
              rect: Rect.fromPoints(a, b),
              kind: kind,
              strokeColor: t.penColor,
              strokeWidth: t.shapeWidth,
              fill: t.shapeFill,
            )
      ..update();
  }

  /// Legt die aufgezogene Form an (zu kleine Formen werden verworfen).
  bool endShapeDrag() {
    final preview = live.shape;
    final pageId = live.pageId;
    _shapeStart = null;
    _shapeKind = null;
    _shapeSettings = null;
    live.clear();
    if (preview == null || pageId == null) return false;
    final r = preview.rect;
    if (preview.isLine ? r.longestSide < 4 : r.shortestSide < 4) return false;
    final ink = _inks[pageId];
    if (ink == null) return false;
    final el = ShapeElement(
      id: _uuid.v4(),
      rect: r,
      kind: preview.kind,
      strokeColor: preview.strokeColor,
      strokeWidth: preview.strokeWidth,
      fill: preview.fill,
      flipX: preview.flipX,
      flipY: preview.flipY,
    );
    final before = ink.elements;
    ink.setElements([...before, el]);
    _pushEdit(pageId, ink.strokes, ink.strokes, before, ink.elements);
    return true;
  }

  // ---------------------------------------------------------- Laserpointer

  LaserTrail? _laser;

  /// [scale] ist der aktuelle Zoom: der Laser bleibt auf dem Bildschirm
  /// gleich groß.
  void beginLaser(String pageId, Offset p, ToolSettings t, {double scale = 1}) {
    final trail = LaserTrail(pageId, t.laserColor, t.laserSize, scale: scale)
      ..points.add(p);
    _laser = trail;
    live.laser.add(trail);
    live.update();
  }

  void extendLaser(Offset p) {
    final t = _laser;
    if (t == null) return;
    if ((t.points.last - p).distance < 0.8 / t.scale) return;
    t.points.add(p);
    live.update();
  }

  void endLaser() {
    _laser?.ended = DateTime.now();
    _laser = null;
    live.tickLaser();
  }

  /// Bricht den laufenden Strich ab (z. B. wenn ein zweiter Finger zoomt).
  void cancelStroke() {
    _active = null;
    _activePoints = null;
    live.clear();
  }

  // ------------------------------------------------------------- Radieren

  List<Stroke>? _eraseBefore;
  List<PageElement>? _eraseElementsBefore;
  String? _erasePage;
  Offset? _eraseLast;

  void beginErase(String pageId, Offset p, ToolSettings t) {
    final ink = _inks[pageId];
    if (ink == null) return;
    _erasePage = pageId;
    _eraseBefore = ink.strokes;
    _eraseElementsBefore = ink.elements;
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
    // Ein Radierer für alles: Striche und Textmarker nur an der berührten
    // Stelle, Objekte (Bilder, Textfelder, Formen, Sticker) bei Berührung.
    final hit = Rect.fromPoints(from, p).inflate(r);
    final keep = [
      for (final e in ink.elements)
        if (!_elementHit(e, hit)) e,
    ];
    if (keep.length != ink.elements.length) ink.setElements(keep);
    final result = erasePartial(ink.strokes, from, p, r);
    if (result != null) ink.setStrokes(result);
    _eraseLast = p;
    live
      ..eraserCenter = p
      ..update();
  }

  void endErase() {
    final pageId = _erasePage;
    final before = _eraseBefore;
    final elementsBefore = _eraseElementsBefore;
    _erasePage = null;
    _eraseBefore = null;
    _eraseElementsBefore = null;
    _eraseLast = null;
    live.clear();
    if (pageId == null || before == null || elementsBefore == null) return;
    final ink = _inks[pageId]!;
    final after = ink.strokes;
    if (!identical(before, after) || !identical(elementsBefore, ink.elements)) {
      _pushEdit(pageId, before, after, elementsBefore, ink.elements);
    }
  }

  /// Trifft der Radierer ein Element? (Bei Formen nur der Umriss bzw.
  /// die Füllung, nicht die leere Fläche einer ungefüllten Form.)
  bool _elementHit(PageElement e, Rect hit) {
    if (!e.bounds.overlaps(hit)) return false;
    if (e is ShapeElement && e.fill == 0 && !e.isLine) {
      final inner = e.rect.deflate(e.strokeWidth / 2 + 6);
      if (e.rotation == 0 &&
          inner.contains(hit.topLeft) &&
          inner.contains(hit.bottomRight)) {
        return false;
      }
    }
    return true;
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
    // Antippen statt Umkreisen: oberstes Element unter dem Punkt wählen.
    if (strokes.isEmpty &&
        elements.isEmpty &&
        path.getBounds().longestSide < 12) {
      final p = poly.first;
      for (final e in ink.elements.reversed) {
        if (e.bounds.contains(p)) {
          select(pageId, const [], [e]);
          return true;
        }
      }
    }
    if (strokes.isEmpty && elements.isEmpty) return false;
    select(pageId, strokes, elements);
    return true;
  }

  /// Wählt alle Inhalte einer Seite aus.
  bool selectAll(String pageId) {
    final ink = _inks[pageId];
    if (ink == null || (ink.strokes.isEmpty && ink.elements.isEmpty)) {
      return false;
    }
    select(pageId, ink.strokes, ink.elements);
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
      ..rotation = 0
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
      r = r == null ? e.bounds : r.expandToInclude(e.bounds);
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
      ..scale = 1
      ..rotation = 0;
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

  /// Laufendes Drehen (um die Mitte der Auswahl).
  void rotateSelection(double angle) {
    selection.rotation = angle;
    selection.update();
  }

  /// Übernimmt Verschiebung/Skalierung/Drehung in die Seite (ein
  /// Widerrufen-Schritt).
  void commitSelectionTransform() {
    final pageId = selection.pageId;
    if (pageId == null) return;
    final d = selection.delta, f = selection.scale, a = selection.rotation;
    if (d == Offset.zero && f == 1 && a == 0) return;
    final anchor = selection.bounds.topLeft;
    final center = selection.currentBounds.center;
    Stroke ts(Stroke s) {
      var r = s;
      if (f != 1) r = r.scaled(anchor, f);
      if (d != Offset.zero) r = r.translated(d);
      if (a != 0) r = r.rotated(center, a);
      return r;
    }

    PageElement te(PageElement e) {
      var r = e;
      if (f != 1) r = r.scaled(anchor, f);
      if (d != Offset.zero) r = r.translated(d);
      if (a != 0) r = r.rotated(center, a);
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
      (e) => switch (e) {
        TextElement() => e.copyWith(color: color),
        ShapeElement() => e.copyWith(strokeColor: color),
        _ => e,
      },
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

  PageElement _withNewId(PageElement e) =>
      PageElement.fromJson({...e.toJson(), 'id': _uuid.v4()}) ?? e;

  /// Füllfarbe ausgewählter Formen (0 = ohne).
  void fillSelection(int fill) {
    final pageId = selection.pageId;
    if (pageId == null) return;
    _replaceSelected(
      pageId,
      (s) => s,
      (e) => e is ShapeElement ? e.copyWith(fill: fill) : e,
    );
  }

  /// Schneidet das ausgewählte Bild zu ([crop] relativ 0…1 zum Original).
  void cropSelectedImage(Rect crop) {
    final pageId = selection.pageId;
    final img = selection.singleImage;
    if (pageId == null || img == null) return;
    final source = _images[img.assetId];
    // Sichtbare Größe im Verhältnis zum bisherigen Ausschnitt anpassen.
    final old = img.crop;
    final sx = img.rect.width / (old.width == 0 ? 1 : old.width);
    final sy = img.rect.height / (old.height == 0 ? 1 : old.height);
    final rect = Rect.fromLTWH(
      img.rect.left + (crop.left - old.left) * sx,
      img.rect.top + (crop.top - old.top) * sy,
      crop.width * sx,
      crop.height * sy,
    );
    if (source == null && rect.isEmpty) return;
    _replaceSelected(
      pageId,
      (s) => s,
      (e) => e is ImageElement ? e.copyWith(rect: rect, crop: crop) : e,
    );
  }

  /// Fügt einen eingebauten Sticker in die Mitte der Seite ein und wählt ihn.
  void insertSticker(String pageId, String sticker, {double aspect = 1}) {
    final ink = _inks[pageId];
    final m = meta(pageId);
    if (ink == null || m == null) return;
    final h = aspect >= 3 ? 44.0 : 96.0;
    final w = h * aspect;
    // Mehrere Sticker nacheinander leicht versetzt.
    final n = ink.elements.whereType<StickerElement>().length % 6;
    final el = StickerElement(
      id: _uuid.v4(),
      rect: Rect.fromCenter(
        center: Offset(m.width / 2, m.height / 2) + Offset(n * 14.0, n * 14.0),
        width: w,
        height: h,
      ),
      sticker: sticker,
    );
    final before = ink.elements;
    ink.setElements([...before, el]);
    _pushEdit(pageId, ink.strokes, ink.strokes, before, ink.elements);
    select(pageId, const [], [el]);
  }

  /// Löscht alle Inhalte einer Seite (ein Widerrufen-Schritt).
  void clearPage(String pageId) {
    final ink = _inks[pageId];
    if (ink == null || (ink.strokes.isEmpty && ink.elements.isEmpty)) return;
    if (selection.pageId == pageId) _resetSelection();
    final sb = ink.strokes, eb = ink.elements;
    ink.setContent(const [], const []);
    _pushEdit(pageId, sb, const [], eb, const []);
  }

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
        italic: t.textItalic,
        underline: t.textUnderline,
        align: t.textAlign,
        font: t.textFont,
        background: t.textBackground,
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
    bool? italic,
    bool? underline,
    int? align,
    TextFont? font,
    int? background,
    double? width,
  }) {
    final e = editing;
    final el = editingElement;
    if (e == null || el == null) return;
    var n = el.copyWith(
      text: text,
      fontSize: fontSize,
      color: color,
      bold: bold,
      italic: italic,
      underline: underline,
      align: align,
      font: font,
      background: background,
      rect: width == null
          ? null
          : Rect.fromLTWH(el.rect.left, el.rect.top, width, el.rect.height),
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
