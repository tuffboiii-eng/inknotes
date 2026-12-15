import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../data/database.dart';
import '../../data/library_repository.dart';
import '../paper/paper_painter.dart';
import '../pdf/pdf_service.dart';
import 'ink/eraser.dart';
import 'ink/stroke.dart';
import 'ink/stroke_renderer.dart';
import 'tool_settings.dart';

/// Tinte einer Seite inklusive zwischengespeichertem Bild (ui.Picture).
///
/// Die Picture wird nur neu aufgenommen, wenn sich die Striche ändern. Ein
/// neuer Stift-Strich wird inkrementell angehängt (alte Picture + neuer Pfad),
/// so bleibt das Schreiben auch auf vollen Seiten flüssig.
class PageInk extends ChangeNotifier {
  PageInk(this.meta);

  PageMeta meta;
  List<Stroke> _strokes = const [];
  bool loaded = false;
  ui.Picture? _picture;

  List<Stroke> get strokes => _strokes;

  ui.Picture get picture => _picture ??= _record(_strokes);

  ui.Picture _record(List<Stroke> strokes) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    paintStrokes(
      canvas,
      strokes,
      pageRect: Offset.zero & Size(meta.width, meta.height),
    );
    return recorder.endRecording();
  }

  void setStrokes(List<Stroke> strokes) {
    _strokes = strokes;
    _picture = null;
    notifyListeners();
  }

  void append(Stroke s) {
    final old = _picture;
    _strokes = [..._strokes, s];
    if (old != null && s.tool == InkTool.pen) {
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

/// Der gerade entstehende Strich bzw. der Radierer-Cursor.
/// Wird bei jeder Stiftbewegung aktualisiert; nur diese Ebene zeichnet neu.
class LiveInk extends ChangeNotifier {
  String? pageId;
  Stroke? stroke;
  Offset? eraserCenter;
  double eraserRadius = 0;

  void update() => notifyListeners();

  void clear() {
    pageId = null;
    stroke = null;
    eraserCenter = null;
    notifyListeners();
  }
}

class _Edit {
  _Edit(this.pageId, this.before, this.after);
  final String pageId;
  final List<Stroke> before;
  final List<Stroke> after;
}

/// Zustand eines geöffneten Notizbuchs: Seiten, Tinte, Undo/Redo, Speichern.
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
    notifyListeners();
  }

  PageInk ink(String pageId) => _inks[pageId]!;

  /// Lädt die Striche einer Seite, sobald sie sichtbar wird.
  Future<void> ensureLoaded(String pageId) async {
    final ink = _inks[pageId];
    if (ink == null || ink.loaded) return;
    ink.loaded = true;
    final bytes = await repo.loadPageStrokes(pageId);
    if (_disposed) return;
    ink.setStrokes(decodeStrokes(bytes));
  }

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
    _activePoints = [p];
    _active = Stroke(
      tool: highlighter ? InkTool.highlighter : InkTool.pen,
      penType: t.penType,
      color: highlighter ? t.highlighterColor : t.penColor,
      width: highlighter ? t.highlighterWidth : t.penWidth,
      points: _activePoints!,
      hasPressure: hasPressure && !highlighter,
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

  void endStroke() {
    final s = _active;
    final pageId = live.pageId;
    _active = null;
    _activePoints = null;
    live.clear();
    if (s == null || pageId == null) return;
    final ink = _inks[pageId];
    if (ink == null) return;
    // Liste einfrieren, damit der Strich unveränderlich ist.
    final stroke = s.withPoints(List.unmodifiable(s.points));
    final before = ink.strokes;
    ink.append(stroke);
    _push(_Edit(pageId, before, ink.strokes));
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
    final after = _inks[pageId]!.strokes;
    if (!identical(before, after)) _push(_Edit(pageId, before, after));
  }

  // ------------------------------------------------------------ Undo/Redo

  void _push(_Edit e) {
    _undo.add(e);
    _redo.clear();
    _markDirty(e.pageId);
    notifyListeners();
  }

  void undo() {
    if (_undo.isEmpty) return;
    final e = _undo.removeLast();
    _redo.add(e);
    _inks[e.pageId]?.setStrokes(e.before);
    _markDirty(e.pageId);
    notifyListeners();
  }

  void redo() {
    if (_redo.isEmpty) return;
    final e = _redo.removeLast();
    _undo.add(e);
    _inks[e.pageId]?.setStrokes(e.after);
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
      if (ink == null) continue;
      await repo.savePageStrokes(id, encodeStrokes(ink.strokes));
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
    await flush();
    return repo.getPages(notebookId);
  }

  @override
  void dispose() {
    _disposed = true;
    flush();
    _sub.cancel();
    live.dispose();
    for (final i in _inks.values) {
      i.dispose();
    }
    super.dispose();
  }
}
