import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inknotes/core/settings.dart';
import 'package:inknotes/data/database.dart';
import 'package:inknotes/data/library_repository.dart';
import 'package:inknotes/features/editor/accessories/accessory_state.dart';
import 'package:inknotes/features/editor/accessories/timer_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Lineal', () {
    final s = AccessoryState.instance;
    setUp(() {
      s.reset();
      s
        ..rulerVisible = true
        ..rulerCenter = const Offset(500, 400)
        ..rulerAngle = 0
        ..rulerLength = 600;
    });

    test('Strich nahe der Kante wird an die Kante gelegt', () {
      // Kante unten liegt bei y = 400 + 38; Strich beginnt knapp darunter.
      final g = s.rulerGuide(const Offset(450, 445), 2);
      expect(g, isNotNull);
      final p = AccessoryState.project(const Offset(620, 470), g!);
      expect(p.dy, closeTo(400 + AccessoryState.rulerWidth / 2 + 2, 1e-9));
      expect(p.dx, closeTo(620, 1e-9));
    });

    test('Weit weg vom Lineal: keine Führung', () {
      expect(s.rulerGuide(const Offset(450, 600), 2), isNull);
      expect(s.rulerGuide(const Offset(1200, 440), 2), isNull);
    });

    test('Gedrehtes Lineal führt entlang der Drehung', () {
      s.rulerAngle = math.pi / 4;
      final n = s.rulerNormal;
      final start = const Offset(500, 400) + n * 40;
      final g = s.rulerGuide(start, 0)!;
      final p = AccessoryState.project(start + const Offset(100, 0), g);
      final d = p - g.origin;
      // Ergebnis liegt auf der 45°-Linie
      expect(d.dx, closeTo(d.dy, 1e-9));
    });
  });

  group('Zoom-Ansicht', () {
    final s = AccessoryState.instance;
    setUp(s.reset);
    const page = Size(600, 800);

    test('Bereich bleibt auf der Seite und hat das Fensterverhältnis', () {
      s.zoomAspect = 0.3;
      final r = s.zoomRegion('p1', page);
      expect(r.height, closeTo(r.width * 0.3, 1e-9));
      s.setZoomRect(r.shift(const Offset(5000, 5000)));
      final moved = s.zoomRegion('p1', page);
      expect(moved.right, lessThanOrEqualTo(page.width + 1e-9));
      expect(moved.bottom, lessThanOrEqualTo(page.height + 1e-9));
    });

    test('Weiterrücken und neue Zeile', () {
      s.zoomAspect = 0.3;
      final r0 = s.zoomRegion('p1', page);
      s.zoomAdvance('p1', page);
      final r1 = s.zoomRegion('p1', page);
      expect(r1.left, greaterThan(r0.left));
      expect(r1.top, r0.top);
      s.zoomAdvance('p1', page, newLine: true);
      final r2 = s.zoomRegion('p1', page);
      expect(r2.left, closeTo(page.width * 0.08, 1e-9));
      expect(r2.top, greaterThan(r1.top));
    });

    test('Andere Seite → neuer Bereich', () {
      s.setZoomRect(const Rect.fromLTWH(300, 500, 200, 60));
      s.zoomRegion('p1', page);
      s.zoomPageId = 'p1';
      final other = s.zoomRegion('p2', page);
      expect(s.zoomPageId, 'p2');
      expect(other.left, closeTo(page.width * 0.08, 1e-9));
    });
  });

  test(
    'Zubehör in der Leiste: hinzufügen, entfernen, bleibt gespeichert',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      ProviderContainer make() => ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
      );
      final c = make();
      final n = c.read(pinnedAccessoriesProvider.notifier);
      expect(c.read(pinnedAccessoriesProvider), isEmpty);
      n.setPinned(Accessory.ruler, true);
      n.setPinned(Accessory.timer, true);
      n.setPinned(Accessory.ruler, false);
      expect(c.read(pinnedAccessoriesProvider), {Accessory.timer});
      c.dispose();
      final c2 = make();
      expect(c2.read(pinnedAccessoriesProvider), {Accessory.timer});
      c2.dispose();
    },
  );

  test('Zeitanzeige', () {
    expect(formatDuration(const Duration(minutes: 4, seconds: 5)), '04:05');
    expect(
      formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '1:02:03',
    );
    expect(
      formatDuration(
        const Duration(seconds: 7, milliseconds: 380),
        tenths: true,
      ),
      '00:07,3',
    );
  });

  test('Aufnahmen werden im Notizbuch gespeichert und gelistet', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = LibraryRepository(db);
    final book = await repo.createNotebook(title: 'Test');
    final id = await repo.addRecording(
      book,
      Uint8List.fromList([1, 2, 3]),
      mime: 'audio/mp4',
      durationMs: 65000,
    );
    await repo.addAsset(book, Uint8List.fromList([9]), mime: 'image/png');
    final list = await repo.listRecordings(book);
    expect(list.map((r) => r.id), [id]);
    expect(list.single.duration, const Duration(seconds: 65));
    expect(await repo.loadAsset(book, id), [1, 2, 3]);
    await repo.deleteAsset(book, id);
    expect(await repo.listRecordings(book), isEmpty);
    await db.close();
  });
}
