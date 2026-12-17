import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/settings.dart';
import '../../../l10n/gen/app_localizations.dart';

/// Zubehör des Editors (Tab „Zubehör“ neben dem Laserpointer).
enum Accessory { ruler, zoom, recorder, timer }

String accessoryLabel(AppLocalizations l, Accessory a) => switch (a) {
  Accessory.ruler => l.accRuler,
  Accessory.zoom => l.accZoom,
  Accessory.recorder => l.accRecorder,
  Accessory.timer => l.accTimer,
};

IconData accessoryIcon(Accessory a) => switch (a) {
  Accessory.ruler => LucideIcons.ruler,
  Accessory.zoom => LucideIcons.zoomIn,
  Accessory.recorder => LucideIcons.mic,
  Accessory.timer => LucideIcons.timer,
};

/// Laufzeit-Zustand des Zubehörs (Lineal-Position, Zoom-Bereich, offene
/// Karten). Ändert sich beim Ziehen sehr oft – daher ein schlichter
/// [ChangeNotifier] statt eines gespeicherten Providers.
String accessoryHint(AppLocalizations l, Accessory a) => switch (a) {
  Accessory.ruler => l.accRulerHint,
  Accessory.zoom => l.accZoomHint,
  Accessory.recorder => l.accRecorderHint,
  Accessory.timer => l.accTimerHint,
};

class AccessoryState extends ChangeNotifier {
  AccessoryState._();
  static final instance = AccessoryState._();

  // ------------------------------------------------------------- Lineal

  bool rulerVisible = false;

  /// Mitte des Lineals in Koordinaten der Arbeitsfläche (null = noch nicht
  /// platziert, dann mittig).
  Offset? rulerCenter;
  double rulerAngle = -math.pi / 12;
  static const rulerWidth = 76.0;

  /// Länge des Lineals (wird an die Arbeitsfläche angepasst).
  double rulerLength = 900;

  // --------------------------------------------------------- Zoom-Ansicht

  bool zoomOpen = false;
  String? zoomPageId;

  /// Bereich auf der Seite (Seitenkoordinaten), der vergrößert wird.
  Rect? zoomRect;

  /// Automatisch weiterrücken, wenn man an den rechten Rand schreibt.
  bool zoomAutoAdvance = true;

  /// Höhe/Breite des Zoom-Fensters (setzt das Fenster selbst).
  double zoomAspect = 0.32;

  /// Der vergrößerte Bereich auf einer Seite der Größe [page] – mit dem
  /// Seitenverhältnis des Fensters und immer ganz auf der Seite.
  Rect zoomRegion(String pageId, Size page) {
    if (zoomPageId != pageId || zoomRect == null) {
      zoomPageId = pageId;
      final w = page.width * 0.42;
      zoomRect = Rect.fromLTWH(page.width * 0.08, page.height * 0.1, w, w);
    }
    final r = zoomRect!;
    final w = r.width.clamp(page.width * 0.15, page.width);
    final h = math.min(w * zoomAspect, page.height);
    return Rect.fromLTWH(
      r.left.clamp(0.0, math.max(0.0, page.width - w)),
      r.top.clamp(0.0, math.max(0.0, page.height - h)),
      w,
      h,
    );
  }

  /// Setzt den Zoom-Bereich (wird beim nächsten Lesen auf die Seite begrenzt).
  void setZoomRect(Rect r) {
    zoomRect = r;
    notifyListeners();
  }

  /// Nach rechts weiterrücken; am Zeilenende an den Anfang der nächsten
  /// Zeile. [page] ist die Seitengröße.
  void zoomAdvance(String pageId, Size page, {bool newLine = false}) {
    final r = zoomRegion(pageId, page);
    final step = r.width * 0.7;
    if (!newLine && r.right + 1 < page.width) {
      setZoomRect(r.shift(Offset(step, 0)));
    } else {
      setZoomRect(
        Rect.fromLTWH(
          page.width * 0.08,
          r.top + r.height * 0.8,
          r.width,
          r.height,
        ),
      );
    }
  }

  // ------------------------------------------------------ Karten (schwebend)

  bool timerOpen = false;
  bool recorderOpen = false;

  /// Finger, die gerade ein Zubehör bedienen (Lineal verschieben, Zoom-
  /// Bereich ziehen) – die Zeichenfläche ignoriert sie.
  final Set<int> claimed = {};

  bool isActive(Accessory a) => switch (a) {
    Accessory.ruler => rulerVisible,
    Accessory.zoom => zoomOpen,
    Accessory.recorder => recorderOpen,
    Accessory.timer => timerOpen,
  };

  void toggle(Accessory a) {
    switch (a) {
      case Accessory.ruler:
        rulerVisible = !rulerVisible;
      case Accessory.zoom:
        zoomOpen = !zoomOpen;
        if (!zoomOpen) {
          zoomRect = null;
          zoomPageId = null;
        }
      case Accessory.recorder:
        recorderOpen = !recorderOpen;
      case Accessory.timer:
        timerOpen = !timerOpen;
    }
    notifyListeners();
  }

  void close(Accessory a) {
    if (isActive(a)) toggle(a);
  }

  void changed() => notifyListeners();

  /// Alles schließen (beim Verlassen des Editors).
  void reset() {
    rulerVisible = false;
    zoomOpen = false;
    zoomRect = null;
    zoomPageId = null;
    timerOpen = false;
    recorderOpen = false;
    claimed.clear();
    notifyListeners();
  }

  // ------------------------------------------------------- Lineal-Geometrie

  Offset get rulerDir => Offset(math.cos(rulerAngle), math.sin(rulerAngle));
  Offset get rulerNormal => Offset(-math.sin(rulerAngle), math.cos(rulerAngle));

  /// Liegt [p] auf dem Lineal?
  bool onRuler(Offset p) {
    final c = rulerCenter;
    if (!rulerVisible || c == null) return false;
    final rel = p - c;
    final along = rel.dx * rulerDir.dx + rel.dy * rulerDir.dy;
    final across = rel.dx * rulerNormal.dx + rel.dy * rulerNormal.dy;
    return along.abs() <= rulerLength / 2 && across.abs() <= rulerWidth / 2;
  }

  /// Beginnt ein Strich nahe einer Linealkante, wird er an dieser Kante
  /// entlang geführt: Liefert Ursprung und Richtung der Führungslinie
  /// (Koordinaten der Arbeitsfläche) oder null. [halfWidth] ist die halbe
  /// Strichbreite auf dem Bildschirm, damit der Strich die Kante berührt.
  ({Offset origin, Offset dir})? rulerGuide(Offset p, double halfWidth) {
    final c = rulerCenter;
    if (!rulerVisible || c == null) return null;
    final rel = p - c;
    final along = rel.dx * rulerDir.dx + rel.dy * rulerDir.dy;
    final across = rel.dx * rulerNormal.dx + rel.dy * rulerNormal.dy;
    if (along.abs() > rulerLength / 2 + 20) return null;
    const reach = 32.0;
    final edge = rulerWidth / 2;
    if ((across.abs() - edge).abs() > reach) return null;
    final side = across >= 0 ? 1.0 : -1.0;
    return (
      origin: c + rulerNormal * (side * (edge + halfWidth)),
      dir: rulerDir,
    );
  }

  /// Projiziert [p] auf die Führungslinie.
  static Offset project(Offset p, ({Offset origin, Offset dir}) g) {
    final rel = p - g.origin;
    final t = rel.dx * g.dir.dx + rel.dy * g.dir.dy;
    return g.origin + g.dir * t;
  }
}

/// Welche Zubehörteile als eigene Knöpfe in der Werkzeugleiste stehen
/// (gespeichert).
class PinnedAccessoriesNotifier extends Notifier<Set<Accessory>> {
  static const _key = 'accessories.pinned';

  @override
  Set<Accessory> build() {
    final raw = ref.watch(sharedPrefsProvider).getStringList(_key);
    if (raw == null) return const {};
    return {
      for (final n in raw)
        for (final a in Accessory.values)
          if (a.name == n) a,
    };
  }

  void setPinned(Accessory a, bool pinned) {
    final next = {...state};
    pinned ? next.add(a) : next.remove(a);
    state = next;
    ref.read(sharedPrefsProvider).setStringList(_key, [
      for (final x in Accessory.values)
        if (next.contains(x)) x.name,
    ]);
  }
}

final pinnedAccessoriesProvider =
    NotifierProvider<PinnedAccessoriesNotifier, Set<Accessory>>(
      PinnedAccessoriesNotifier.new,
    );
