import 'dart:math' as math;
import 'dart:ui';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inknotes/core/appearance.dart';
import 'package:inknotes/core/settings.dart';
import 'package:inknotes/features/editor/toolbar/editor_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:inknotes/data/database.dart';
import 'package:inknotes/data/library_repository.dart';
import 'package:inknotes/features/editor/editor_controller.dart';
import 'package:inknotes/features/editor/elements/page_element.dart';
import 'package:inknotes/features/editor/elements/stickers.dart';
import 'package:inknotes/features/editor/ink/scribble.dart';
import 'package:inknotes/features/editor/ink/shape_recognizer.dart';
import 'package:inknotes/features/editor/ink/stroke.dart';
import 'package:inknotes/features/editor/ink/stroke_renderer.dart';
import 'package:inknotes/features/editor/tool_settings.dart';

void main() {
  group('Redesign: Editor-Funktionen', () {
    late AppDatabase db;
    late LibraryRepository repo;
    late EditorController c;
    late String pageId;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      db = AppDatabase(NativeDatabase.memory());
      repo = LibraryRepository(db);
      final book = await repo.createNotebook(title: 'T');
      c = EditorController(notebookId: book, repo: repo);
      for (var i = 0; i < 50 && c.pages.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      pageId = c.pages.first.id;
      await c.ensureLoaded(pageId);
    });
    tearDown(() async {
      c.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await db.close();
    });

    void draw(
      List<Offset> pts, {
      ToolSettings t = const ToolSettings(),
      bool end = true,
    }) {
      c.beginStroke(
        pageId,
        InkPoint(pts.first.dx, pts.first.dy, 0.5),
        t,
        hasPressure: false,
      );
      for (final p in pts.skip(1)) {
        c.extendStroke(InkPoint(p.dx, p.dy, 0.5));
      }
      if (end) c.endStroke();
    }

    List<Offset> line(Offset a, Offset b, [int n = 20]) => [
      for (var i = 0; i <= n; i++) Offset.lerp(a, b, i / n)!,
    ];

    test('Wegkritzeln löscht Geschriebenes darunter (widerrufbar)', () {
      // ein „Wort“ und ein Strich weiter unten, der stehen bleiben soll
      draw(line(const Offset(100, 100), const Offset(160, 104)));
      draw(line(const Offset(100, 300), const Offset(160, 300)));
      expect(c.ink(pageId).strokes.length, 2);
      // Zickzack über das Wort
      final zig = <Offset>[
        for (var i = 0; i <= 60; i++)
          Offset(95 + (i % 10 < 5 ? i % 5 : 5 - i % 5) * 15.0, 92 + i * 0.3),
      ];
      c.beginStroke(
        pageId,
        InkPoint(zig.first.dx, zig.first.dy, 0.5),
        const ToolSettings(),
        hasPressure: false,
      );
      for (final p in zig.skip(1)) {
        c.extendStroke(InkPoint(p.dx, p.dy, 0.5));
      }
      c.endStroke(scribbleErase: true);
      expect(c.lastScribbleErased, 1);
      final left = c.ink(pageId).strokes;
      expect(left.length, 1);
      expect(left.single.points.first.y, 300);
      c.undo();
      expect(c.ink(pageId).strokes.length, 2);
    });

    test('Kritzeln auf leerer Fläche bleibt ein normaler Strich', () {
      final zig = <Offset>[
        for (var i = 0; i <= 60; i++)
          Offset(300 + (i % 10 < 5 ? i % 5 : 5 - i % 5) * 15.0, 400 + i * 0.3),
      ];
      c.beginStroke(
        pageId,
        InkPoint(zig.first.dx, zig.first.dy, 0.5),
        const ToolSettings(),
        hasPressure: false,
      );
      for (final p in zig.skip(1)) {
        c.extendStroke(InkPoint(p.dx, p.dy, 0.5));
      }
      c.endStroke(scribbleErase: true);
      expect(c.lastScribbleErased, 0);
      expect(c.ink(pageId).strokes.length, 1);
    });

    test('Form aufziehen legt ein Formelement an (widerrufbar)', () {
      final t = const ToolSettings().copyWith(
        tool: EditorTool.shape,
        shapeTool: ShapeTool.rectangle,
        shapeFill: 0xFFC9E6FB,
      );
      c.beginShapeDrag(pageId, const Offset(50, 60), t);
      c.extendShapeDrag(const Offset(150, 120));
      expect(c.live.shape, isNotNull);
      expect(c.endShapeDrag(), isTrue);
      final e = c.ink(pageId).elements.single as ShapeElement;
      expect(e.kind, ShapeTool.rectangle);
      expect(e.rect, const Rect.fromLTRB(50, 60, 150, 120));
      expect(e.fill, 0xFFC9E6FB);
      c.undo();
      expect(c.ink(pageId).elements, isEmpty);
    });

    test('Linien rasten waagerecht ein, zu kleine Formen entfallen', () {
      final t = const ToolSettings().copyWith(shapeTool: ShapeTool.arrow);
      c.beginShapeDrag(pageId, const Offset(10, 10), t);
      c.extendShapeDrag(const Offset(200, 13));
      expect(c.endShapeDrag(), isTrue);
      final e = c.ink(pageId).elements.single as ShapeElement;
      final (a, b) = e.endpoints;
      expect(a.dy, closeTo(b.dy, 0.01));
      c.beginShapeDrag(pageId, const Offset(10, 10), t);
      c.extendShapeDrag(const Offset(11, 11));
      expect(c.endShapeDrag(), isFalse);
    });

    test('Halten wandelt den Strich in eine saubere Form', () {
      final pts = [
        for (var i = 0; i <= 60; i++)
          Offset(
            200 + math.cos(i / 60 * 2 * math.pi) * 80,
            200 + math.sin(i / 60 * 2 * math.pi) * 50,
          ),
      ];
      draw(pts, end: false);
      expect(c.snapActiveStroke(), isNotNull);
      c.endStroke();
      expect(c.ink(pageId).strokes.single.tool, InkTool.shape);
    });

    test('Halten macht eine wackelige Linie gerade, Ende folgt dem Stift', () {
      // Leicht gebogener, offener Strich (keine erkennbare Form).
      final pts = [
        for (var i = 0; i <= 40; i++)
          Offset(20 + i * 6.0, 100 + math.sin(i / 40 * math.pi) * 30),
      ];
      draw(pts, end: false);
      expect(c.snapActiveStroke(), ShapeKind.line);
      // Weiterziehen: das Ende folgt, die Linie bleibt gerade (waagerecht
      // eingerastet).
      c.extendStroke(const InkPoint(320, 102, 0.5));
      c.endStroke();
      final s = c.ink(pageId).strokes.single;
      expect(s.points.first.x, closeTo(20, 0.01));
      expect(s.points.last.x, closeTo(320, 1));
      for (final q in s.points) {
        expect(q.y, closeTo(100, 0.5));
      }
    });

    test('Textmarker: Deckkraft im Alphakanal, gerade Linie', () {
      final t = const ToolSettings().copyWith(
        tool: EditorTool.highlighter,
        highlighterOpacity: 0.5,
        highlighterStraight: true,
      );
      draw([
        const Offset(10, 10),
        const Offset(60, 40),
        const Offset(120, 12),
      ], t: t);
      final s = c.ink(pageId).strokes.single;
      expect(s.tool, InkTool.highlighter);
      expect((s.color >> 24) & 0xFF, closeTo(128, 1));
      // gerade: alle Punkte auf der Verbindung Anfang → Ende
      expect(s.points.first.x, 10);
      expect(s.points.last.x, 120);
      for (final p in s.points) {
        expect(p.y, closeTo(10 + (p.x - 10) / 110 * 2, 0.5));
      }
    });

    test('Ein Radierer für alles: nur die berührte Stelle', () {
      draw(line(const Offset(10, 100), const Offset(300, 100)));
      draw(
        line(const Offset(10, 200), const Offset(300, 200)),
        t: const ToolSettings().copyWith(tool: EditorTool.highlighter),
      );
      final t = const ToolSettings().copyWith(tool: EditorTool.eraser);
      c.beginErase(pageId, const Offset(150, 50), t);
      c.eraseTo(const Offset(150, 250), t);
      c.endErase();
      final left = c.ink(pageId).strokes;
      // Beide Linien in zwei Teile geteilt, nichts komplett gelöscht.
      expect(left.where((s) => s.tool == InkTool.pen), hasLength(2));
      expect(left.where((s) => s.tool == InkTool.highlighter), hasLength(2));
      c.undo();
      expect(c.ink(pageId).strokes, hasLength(2));
    });

    test('Objekt-Radierer entfernt Sticker, Widerrufen holt ihn zurück', () {
      c.insertSticker(pageId, 'star');
      c.clearSelection();
      final el = c.ink(pageId).elements.single;
      final t = const ToolSettings().copyWith(tool: EditorTool.eraser);
      c.beginErase(pageId, el.rect.center, t);
      c.eraseTo(el.rect.center + const Offset(5, 5), t);
      c.endErase();
      expect(c.ink(pageId).elements, isEmpty);
      c.undo();
      expect(c.ink(pageId).elements.single.id, el.id);
    });

    test('Auswahl drehen: Drehung bleibt beim Speichern erhalten', () {
      c.insertSticker(pageId, 'heart');
      expect(c.selection.elements, hasLength(1));
      c.rotateSelection(math.pi / 2);
      c.commitSelectionTransform();
      final e = c.ink(pageId).elements.single;
      expect(e.rotation, closeTo(math.pi / 2, 1e-6));
      final back = decodeElements(encodeElements([e])).single;
      expect(back.rotation, closeTo(math.pi / 2, 1e-6));
      expect(back, isA<StickerElement>());
    });

    test('Alles auswählen, Seite leeren, Widerrufen', () {
      draw(line(const Offset(10, 10), const Offset(100, 10)));
      c.insertSticker(pageId, 'check');
      c.clearSelection();
      expect(c.selectAll(pageId), isTrue);
      expect(c.selection.strokes.length, 1);
      expect(c.selection.elements.length, 1);
      c.clearSelection();
      c.clearPage(pageId);
      expect(c.ink(pageId).strokes, isEmpty);
      expect(c.ink(pageId).elements, isEmpty);
      c.undo();
      expect(c.ink(pageId).strokes.length, 1);
      expect(c.ink(pageId).elements.length, 1);
    });

    test('Laserpointer hinterlässt nichts auf der Seite', () {
      final t = const ToolSettings().copyWith(tool: EditorTool.laser);
      c.beginLaser(pageId, const Offset(10, 10), t);
      c.extendLaser(const Offset(50, 50));
      c.endLaser();
      expect(c.live.laser, hasLength(1));
      expect(c.ink(pageId).strokes, isEmpty);
      expect(c.canUndo, isFalse);
    });

    test('Laserpointer bleibt beim Zoomen gleich groß', () {
      final t = const ToolSettings().copyWith(tool: EditorTool.laser);
      c.beginLaser(pageId, const Offset(10, 10), t, scale: 4);
      c.endLaser();
      final trail = c.live.laser.last;
      // Auf der Seite ein Viertel so breit → auf dem Bildschirm gleich groß.
      expect(trail.size * 4, closeTo(t.laserSize, 1e-9));
    });

    test('Radierer: früher gespeichertes „ganze Striche“ wird Bereich', () {
      final old = ToolSettings.fromJson({'eraserMode': 0});
      expect(old.eraserMode, EraserMode.area);
      final mine = ToolSettings.fromJson(
        const ToolSettings().copyWith(eraserMode: EraserMode.stroke).toJson(),
      );
      expect(mine.eraserMode, EraserMode.stroke);
      expect(const ToolSettings().eraserMode, EraserMode.area);
    });

    test('Seite drehen und Lesezeichen', () async {
      final before = c.pages.first;
      await repo.rotatePage(pageId);
      await repo.setPageBookmark(pageId, true);
      final p = await repo.getPage(pageId);
      expect(p.width, before.height);
      expect(p.height, before.width);
      expect(p.bookmarked, isTrue);
    });
  });

  test('Elemente: alle Eigenschaften überstehen JSON', () {
    final els = <PageElement>[
      const TextElement(
        id: 't',
        rect: Rect.fromLTWH(1, 2, 100, 30),
        text: 'Hallo',
        fontSize: 24,
        color: 0xFF112233,
        bold: true,
        italic: true,
        underline: true,
        align: 1,
        font: TextFont.serif,
        background: 0xFFFFF3B0,
      ),
      const ShapeElement(
        id: 's',
        rect: Rect.fromLTWH(5, 5, 50, 40),
        kind: ShapeTool.roundedRect,
        strokeColor: 0xFF000000,
        strokeWidth: 3,
        fill: 0xFFC9E6FB,
        rotation: 0.3,
      ),
      const ImageElement(
        id: 'i',
        rect: Rect.fromLTWH(0, 0, 10, 10),
        assetId: 'a',
        crop: Rect.fromLTRB(0.1, 0.2, 0.9, 0.8),
      ),
    ];
    final back = decodeElements(encodeElements(els));
    final t = back[0] as TextElement;
    expect(t.italic && t.underline && t.bold, isTrue);
    expect(t.align, 1);
    expect(t.font, TextFont.serif);
    expect(t.background, 0xFFFFF3B0);
    final s = back[1] as ShapeElement;
    expect(s.kind, ShapeTool.roundedRect);
    expect(s.fill, 0xFFC9E6FB);
    expect(s.rotation, closeTo(0.3, 1e-9));
    expect(
      (back[2] as ImageElement).crop,
      const Rect.fromLTRB(0.1, 0.2, 0.9, 0.8),
    );
  });

  test('Werkzeug-Einstellungen: neue Felder werden gespeichert', () {
    final t = const ToolSettings().copyWith(
      highlighterOpacity: 0.6,
      highlighterStraight: true,
      eraseHighlighter: false,
      textItalic: true,
      textFont: TextFont.mono,
      favoriteColors: [0xFF123456],
      recentColors: [0xFF654321],
      shapeTool: ShapeTool.ellipse,
      laserColor: 0xFF00FF00,
      readOnly: true,
      hiddenTools: {'laser'},
    );
    final b = ToolSettings.fromJson(t.toJson());
    expect(b.highlighterOpacity, 0.6);
    expect(b.highlighterStraight, isTrue);
    expect(b.eraseHighlighter, isFalse);
    expect(b.textItalic, isTrue);
    expect(b.textFont, TextFont.mono);
    expect(b.favoriteColors, [0xFF123456]);
    expect(b.recentColors, [0xFF654321]);
    expect(b.shapeTool, ShapeTool.ellipse);
    expect(b.laserColor, 0xFF00FF00);
    expect(b.readOnly, isTrue);
    expect(b.hiddenTools, {'laser'});
  });

  test('Alle Sticker haben eine Zeichnung', () {
    final rec = PictureRecorder();
    final canvas = Canvas(rec);
    for (final s in kStickers) {
      paintSticker(canvas, s.id, const Rect.fromLTWH(0, 0, 100, 100));
    }
    rec.endRecording().dispose();
    expect(kStickers.map((s) => s.id).toSet().length, kStickers.length);
  });

  group('Größenregler', () {
    test('jedes Werkzeug merkt sich seine eigene Größe', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      );
      final n = c.read(toolSettingsProvider.notifier);
      for (final (tool, v) in [
        (EditorTool.pen, 3.3),
        (EditorTool.highlighter, 20.0),
        (EditorTool.eraser, 25.0),
        (EditorTool.shape, 5.5),
        (EditorTool.laser, 12.0),
      ]) {
        n.selectTool(tool);
        n.selectWidthIndex(2);
        n.setWidthValue(2, v);
      }
      final t = c.read(toolSettingsProvider);
      expect(t.penWidths[2], 3.3);
      expect(t.highlighterWidths[2], 20);
      expect(t.eraserSizes[2], 25);
      expect(t.shapeWidth, 5.5);
      expect(t.laserSize, 12);
      // wird (verzögert) gespeichert und wieder geladen
      await Future<void>.delayed(const Duration(milliseconds: 400));
      c.dispose();
      final c2 = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      );
      final t2 = c2.read(toolSettingsProvider);
      expect(t2.shapeWidth, 5.5);
      expect(t2.laserSize, 12);
      expect(t2.penWidths[2], 3.3);
      c2.dispose();
    });

    test('alte Einstellungen: Lasergröße und Formstärke übernommen', () {
      final t = ToolSettings.fromJson({
        'laserSize': 9,
        'penWidths': [1.0, 2.5, 4.0],
        'penWidthIndex': 2,
      });
      expect(t.laserSize, 9);
      expect(t.shapeWidth, 4.0);
    });
  });

  group('Glattere Tinte', () {
    test('Verdichten geht durch alle Punkte und füllt Lücken', () {
      final pts = [
        const InkPoint(0, 0, 0.2),
        const InkPoint(20, 10, 0.6),
        const InkPoint(40, 0, 0.4),
      ];
      final out = densifyPoints(pts, hasPressure: true, step: 1);
      expect(out.length, greaterThan(30));
      for (final p in pts) {
        expect(out.any((o) => o.x == p.x && o.y == p.y), isTrue);
      }
      // keine großen Sprünge mehr
      for (var i = 1; i < out.length; i++) {
        final d = math.sqrt(
          math.pow(out[i].x - out[i - 1].x, 2) +
              math.pow(out[i].y - out[i - 1].y, 2),
        );
        expect(d, lessThan(2.5));
      }
      // Druck liegt zwischen den Nachbarwerten
      expect(
        out.every((o) => o.pressure! >= 0.2 && o.pressure! <= 0.6),
        isTrue,
      );
    });

    test('Geschätzter Druck: langsam dicker als schnell', () {
      final slow = simulatePressure([
        for (var i = 0; i < 30; i++) InkPoint(i * 0.3, 0, 0.5),
      ], 4);
      final fast = simulatePressure([
        for (var i = 0; i < 30; i++) InkPoint(i * 6.0, 0, 0.5),
      ], 4);
      expect(slow.last.pressure, greaterThan(fast.last.pressure));
    });
  });

  group('Wegkritzeln erkennen', () {
    test('Zickzack ja, Linie/Bogen/Buchstabe nein', () {
      final zig = [
        for (var i = 0; i <= 40; i++)
          Offset((i % 8 < 4 ? i % 4 : 4 - i % 4) * 10.0, i * 0.5),
      ];
      expect(isScribble(zig), isTrue);
      expect(
        isScribble([for (var i = 0; i <= 40; i++) Offset(i * 3.0, 0)]),
        isFalse,
      );
      expect(
        isScribble([
          for (var i = 0; i <= 40; i++)
            Offset(i * 3.0, 20 * math.sin(i / 40 * math.pi)),
        ]),
        isFalse,
      );
      // „u“-artiger Buchstabe: nur ein Wechsel
      expect(
        isScribble([
          for (var i = 0; i <= 30; i++)
            Offset(i * 0.6, 10 * math.cos(i / 30 * 2 * math.pi)),
        ]),
        isFalse,
      );
    });
  });

  test(
    'Anpassen: Farben werden gespeichert, angewandt und zurückgesetzt',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      );
      expect(c.read(appearanceProvider).isDefault, isTrue);
      c
          .read(appearanceProvider.notifier)
          .update((a) => a.copyWith(header: 0xFF1F3A33, paper: 0xFFFFF6CC));
      c.dispose();
      final c2 = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      );
      final a = c2.read(appearanceProvider);
      expect(a.header, 0xFF1F3A33);
      expect(a.paper, 0xFFFFF6CC);
      EditorColors.apply(a);
      expect(EditorColors.nav, const Color(0xFF1F3A33));
      c2.read(appearanceProvider.notifier).reset();
      expect(c2.read(appearanceProvider).isDefault, isTrue);
      EditorColors.apply(const Appearance());
      c2.dispose();
    },
  );
}
