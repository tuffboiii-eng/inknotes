import 'dart:math' as math;
import 'dart:ui';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inknotes/data/database.dart';
import 'package:inknotes/data/library_repository.dart';
import 'package:inknotes/features/editor/editor_controller.dart';
import 'package:inknotes/features/editor/elements/page_element.dart';
import 'package:inknotes/features/editor/ink/shape_recognizer.dart';
import 'package:inknotes/features/editor/ink/stroke.dart';
import 'package:inknotes/features/editor/tool_settings.dart';

/// Zittrige „Handzeichnung“ entlang einer Punktfolge.
List<Offset> wobble(List<Offset> pts, {double amp = 1.5}) {
  final r = math.Random(7);
  return [
    for (final p in pts)
      p + Offset((r.nextDouble() - 0.5) * amp, (r.nextDouble() - 0.5) * amp),
  ];
}

List<Offset> polyline(List<Offset> corners, {int perEdge = 20}) {
  final out = <Offset>[];
  for (var i = 0; i < corners.length - 1; i++) {
    for (var j = 0; j < perEdge; j++) {
      out.add(Offset.lerp(corners[i], corners[i + 1], j / perEdge)!);
    }
  }
  out.add(corners.last);
  return out;
}

void main() {
  group('Formerkennung', () {
    test('Linie', () {
      final s = recognizeShape(
        wobble(polyline([const Offset(10, 10), const Offset(200, 14)])),
      );
      expect(s?.kind, ShapeKind.line);
      // eingerastet auf waagerecht
      expect((s!.points.first.dy - s.points.last.dy).abs(), lessThan(0.5));
    });

    test('Rechteck', () {
      final s = recognizeShape(
        wobble(
          polyline(const [
            Offset(20, 20),
            Offset(220, 22),
            Offset(218, 140),
            Offset(22, 138),
            Offset(24, 26),
          ]),
        ),
      );
      expect(s?.kind, ShapeKind.rectangle);
    });

    test('Dreieck', () {
      final s = recognizeShape(
        wobble(
          polyline(const [
            Offset(100, 10),
            Offset(190, 170),
            Offset(10, 168),
            Offset(98, 14),
          ]),
        ),
      );
      expect(s?.kind, ShapeKind.triangle);
    });

    test('Ellipse', () {
      final pts = [
        for (var i = 0; i <= 80; i++)
          Offset(
            150 + 100 * math.cos(2 * math.pi * i / 80),
            100 + 60 * math.sin(2 * math.pi * i / 80),
          ),
      ];
      expect(recognizeShape(wobble(pts))?.kind, ShapeKind.ellipse);
    });

    test('Gekritzel bleibt frei', () {
      final r = math.Random(3);
      final pts = [
        for (var i = 0; i < 60; i++)
          Offset(r.nextDouble() * 200, r.nextDouble() * 200),
      ];
      expect(recognizeShape(pts), isNull);
    });
  });

  test('Elemente: JSON hin und zurück', () {
    final list = <PageElement>[
      const TextElement(
        id: 'a',
        rect: Rect.fromLTWH(10, 20, 200, 30),
        text: 'Hallo',
        fontSize: 20,
        color: 0xFF1F5FD9,
        bold: true,
      ),
      const ImageElement(
        id: 'b',
        rect: Rect.fromLTWH(5, 6, 70, 80),
        assetId: 'x',
      ),
    ];
    final back = decodeElements(encodeElements(list));
    expect(back.length, 2);
    final t = back[0] as TextElement;
    expect(t.text, 'Hallo');
    expect(t.bold, isTrue);
    expect(t.rect, const Rect.fromLTWH(10, 20, 200, 30));
    expect((back[1] as ImageElement).assetId, 'x');
    expect(decodeElements('kaputt'), isEmpty);
  });

  group('Editor', () {
    late AppDatabase db;
    late LibraryRepository repo;
    late EditorController c;
    late String pageId;

    setUp(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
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

    void draw(List<Offset> pts, {EditorTool tool = EditorTool.pen}) {
      final t = const ToolSettings().copyWith(tool: tool);
      c.beginStroke(
        pageId,
        InkPoint(pts.first.dx, pts.first.dy, 0.5),
        t,
        hasPressure: false,
      );
      for (final p in pts.skip(1)) {
        c.extendStroke(InkPoint(p.dx, p.dy, 0.5));
      }
      c.endStroke();
    }

    test('Form-Werkzeug ersetzt den Strich durch die ideale Form', () {
      draw(
        wobble(polyline([const Offset(10, 10), const Offset(200, 12)])),
        tool: EditorTool.shape,
      );
      final s = c.ink(pageId).strokes.single;
      expect(s.tool, InkTool.shape);
      expect(s.points.first.y, closeTo(s.points.last.y, 0.5));
    });

    test('Lasso auswählen, verschieben, widerrufen, löschen', () {
      draw(polyline([const Offset(100, 100), const Offset(150, 120)]));
      draw(polyline([const Offset(400, 400), const Offset(450, 420)]));
      c.beginLasso(pageId, const Offset(80, 80));
      for (final p in const [
        Offset(200, 80),
        Offset(200, 160),
        Offset(80, 160),
      ]) {
        c.extendLasso(p);
      }
      expect(c.endLasso(), isTrue);
      expect(c.selection.strokes.length, 1);

      c.moveSelection(const Offset(10, 20));
      c.commitSelectionTransform();
      final moved = c.ink(pageId).strokes.first;
      expect(moved.points.first.x, closeTo(110, 0.01));
      expect(moved.points.first.y, closeTo(120, 0.01));

      c.undo();
      expect(c.selection.isEmpty, isTrue);
      expect(c.ink(pageId).strokes.first.points.first.x, closeTo(100, 0.01));

      c.select(pageId, [c.ink(pageId).strokes.first], const []);
      c.copySelection();
      c.deleteSelection();
      expect(c.ink(pageId).strokes.length, 1);
      c.paste(pageId);
      expect(c.ink(pageId).strokes.length, 2);
      expect(c.selection.strokes.length, 1);
    });

    test('Textbox anlegen, tippen, leere wird verworfen', () {
      const t = ToolSettings(tool: EditorTool.text);
      c.startText(pageId, const Offset(50, 50), t);
      c.updateEditingText(text: 'Hallo Welt');
      c.endText();
      final el = c.ink(pageId).elements.single as TextElement;
      expect(el.text, 'Hallo Welt');
      expect(el.rect.height, greaterThan(10));

      c.startText(pageId, const Offset(50, 400), t);
      c.endText();
      expect(c.ink(pageId).elements.length, 1);

      c.undo();
      expect(c.ink(pageId).elements, isEmpty);
    });

    test('Inhalt wird gespeichert und neu geladen', () async {
      draw(polyline([const Offset(10, 10), const Offset(60, 60)]));
      c.startText(pageId, const Offset(50, 50), const ToolSettings());
      c.updateEditingText(text: 'gespeichert');
      c.endText();
      await c.flush();
      final (strokes, elements) = await repo.loadPageContent(pageId);
      expect(decodeStrokes(strokes).length, 1);
      expect(
        (decodeElements(elements).single as TextElement).text,
        'gespeichert',
      );
    });
  });
}
