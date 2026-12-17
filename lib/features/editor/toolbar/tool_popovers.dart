import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../library/widgets/popover_menu.dart';
import '../../pdf/pdf_service.dart';
import '../editor_controller.dart';
import '../elements/sticker_store.dart';
import '../elements/stickers.dart';
import '../ink/stroke.dart';
import '../tool_settings.dart';
import 'color_picker.dart';
import 'editor_theme.dart';
import 'pen_glyph.dart';

/// Welche Einstellungen gerade offen sind (höchstens eine).
enum EditorPopover {
  pen,
  highlighter,
  eraser,
  lasso,
  shape,
  text,
  laser,
  elements,
  more,

  /// Größenregler des aktuellen Werkzeugs (aus der Unterleiste).
  size,

  /// Farbauswahl des aktuellen Werkzeugs (aus der Unterleiste).
  color,
}

/// Popover zu einem Werkzeug (null = Werkzeug ohne Einstellungen).
EditorPopover? popoverFor(EditorTool t) => switch (t) {
  EditorTool.pen => EditorPopover.pen,
  EditorTool.highlighter => EditorPopover.highlighter,
  EditorTool.eraser => EditorPopover.eraser,
  EditorTool.lasso => EditorPopover.lasso,
  EditorTool.shape => EditorPopover.shape,
  EditorTool.text => EditorPopover.text,
  EditorTool.laser => EditorPopover.laser,
  EditorTool.hand => null,
};

/// Was die Popover von der Arbeitsfläche brauchen.
class PopoverHost {
  const PopoverHost({
    required this.controller,
    required this.currentPageId,
    required this.close,
    required this.paste,
    required this.clearPage,
    required this.toggleToolbars,
    required this.showShortcuts,
  });

  final EditorController controller;
  final String? Function() currentPageId;
  final VoidCallback close;
  final VoidCallback paste;
  final VoidCallback clearPage;
  final VoidCallback toggleToolbars;
  final VoidCallback showShortcuts;
}

/// Baut den Inhalt des Popovers [p].
Widget buildEditorPopover(EditorPopover p, PopoverHost host) => switch (p) {
  EditorPopover.pen => _PenPopover(host),
  EditorPopover.highlighter => _HighlighterPopover(host),
  EditorPopover.eraser => _EraserPopover(host),
  EditorPopover.lasso => _LassoPopover(host),
  EditorPopover.shape => _ShapePopover(host),
  EditorPopover.text => _TextPopover(host),
  EditorPopover.laser => _LaserPopover(host),
  EditorPopover.elements => _StickerPopover(host),
  EditorPopover.more => _MorePopover(host),
  EditorPopover.size => _SizePopover(host),
  EditorPopover.color => _ColorPopover(host),
};

/// Bevorzugte Breite je Popover.
double popoverWidth(EditorPopover p) => switch (p) {
  EditorPopover.elements => 360,
  EditorPopover.shape => 340,
  EditorPopover.text => 340,
  EditorPopover.more => 300,
  EditorPopover.size => 300,
  _ => 320,
};

String penTypeLabel(AppLocalizations l, PenType p) => switch (p) {
  PenType.fountain => l.penFountain,
  PenType.ballpoint => l.penBallpoint,
  PenType.pencil => l.penPencil,
  PenType.brush => l.penBrush,
};

IconData penTypeIcon(PenType p) => switch (p) {
  PenType.fountain => LucideIcons.penTool,
  PenType.ballpoint => LucideIcons.pen,
  PenType.pencil => LucideIcons.pencil,
  PenType.brush => LucideIcons.brush,
};

String shapeLabel(AppLocalizations l, ShapeTool s) => switch (s) {
  ShapeTool.auto => l.shapeAuto,
  ShapeTool.line => l.shapeLine,
  ShapeTool.arrow => l.shapeArrow,
  ShapeTool.rectangle => l.shapeRectangle,
  ShapeTool.roundedRect => l.shapeRoundedRect,
  ShapeTool.ellipse => l.shapeEllipse,
  ShapeTool.triangle => l.shapeTriangle,
  ShapeTool.polygon => l.shapePolygon,
};

IconData shapeIcon(ShapeTool s) => switch (s) {
  ShapeTool.auto => LucideIcons.wandSparkles,
  ShapeTool.line => LucideIcons.minus,
  ShapeTool.arrow => LucideIcons.moveUpRight,
  ShapeTool.rectangle => LucideIcons.square,
  ShapeTool.roundedRect => LucideIcons.squareRoundCorner,
  ShapeTool.ellipse => LucideIcons.circle,
  ShapeTool.triangle => LucideIcons.triangle,
  ShapeTool.polygon => LucideIcons.pentagon,
};

// ------------------------------------------------------------ Bausteine

/// Wie die Größe eines Werkzeugs in der Vorschau gezeigt wird.
enum SizePreview { pen, highlighter, eraser, laser, shape }

/// Größenregler für alle Werkzeuge (einheitlich): Titel mit aktuellem Wert,
/// Live-Vorschau, stufenloser Regler und drei Vorgaben. Der Regler ändert die
/// gerade gewählte Vorgabe – so merkt sich jedes Werkzeug seine Größen.
///
/// Der Regler verläuft quadratisch: kleine Werte (feine Stifte) lassen sich
/// genauso präzise einstellen wie große.
class SizeControl extends ConsumerWidget {
  const SizeControl({
    super.key,
    required this.title,
    required this.values,
    required this.index,
    required this.min,
    required this.max,
    required this.color,
    required this.preview,
    this.opacity = 1,
    this.diameter = false,
  });

  final String title;
  final List<double> values;
  final int index;
  final double min;
  final double max;
  final Color color;
  final SizePreview preview;
  final double opacity;

  /// Wert ist ein Radius, angezeigt wird der Durchmesser (Radierer).
  final bool diameter;

  static String format(double v) =>
      v < 10 ? v.toStringAsFixed(1) : v.round().toString();

  double _toT(double v) => math.sqrt(((v - min) / (max - min)).clamp(0.0, 1.0));
  double _fromT(double t) => min + (max - min) * t * t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.read(toolSettingsProvider.notifier);
    final i = index.clamp(0, values.length - 1);
    final v = values[i];
    final shown = diameter ? v * 2 : v;

    // Punktgröße der Vorgaben: relativ zum Bereich, gut unterscheidbar.
    double dot(double x) => 4 + 16 * _toT(x);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        PopoverLabel(
          title,
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '${diameter ? 'Ø ' : ''}${format(shown)} pt',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: EditorColors.text,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
        // Live-Vorschau
        Container(
          height: 56,
          decoration: BoxDecoration(
            color: const Color(0xFFFBF8F1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: CustomPaint(
              painter: _SizePreviewPainter(
                kind: preview,
                value: v,
                color: color,
                opacity: opacity,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        // Stufenloser Regler (Maus, Finger, Pencil)
        SliderTheme(
          data: SliderThemeData(
            trackHeight: 6,
            activeTrackColor: EditorColors.accent,
            inactiveTrackColor: Colors.white.withValues(alpha: 0.14),
            thumbColor: Colors.white,
            overlayColor: EditorColors.accent.withValues(alpha: 0.2),
            thumbShape: const RoundSliderThumbShape(
              enabledThumbRadius: 11,
              elevation: 3,
            ),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 22),
            trackShape: const RoundedRectSliderTrackShape(),
          ),
          child: Slider(
            value: _toT(v),
            onChanged: (t) => n.setWidthValue(i, _fromT(t)),
          ),
        ),
        // Vorgaben
        Row(
          children: [
            for (var k = 0; k < values.length; k++) ...[
              if (k > 0) const SizedBox(width: 8),
              Expanded(
                child: ToggleChip(
                  selected: k == i,
                  width: double.infinity,
                  onTap: () => n.selectWidthIndex(k),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Dot(
                        size: dot(values[k]),
                        color: k == i
                            ? Colors.white
                            : color.withValues(alpha: 1),
                        square: preview == SizePreview.highlighter,
                        ring: preview == SizePreview.eraser,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        format(diameter ? values[k] * 2 : values[k]),
                        style: const TextStyle(
                          fontSize: 12,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _SizePreviewPainter extends CustomPainter {
  _SizePreviewPainter({
    required this.kind,
    required this.value,
    required this.color,
    required this.opacity,
  });

  final SizePreview kind;
  final double value;
  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    switch (kind) {
      case SizePreview.pen:
      case SizePreview.highlighter:
        final hl = kind == SizePreview.highlighter;
        final w = value.clamp(0.4, size.height - 10);
        final path = Path()..moveTo(24, c.dy);
        for (var x = 24.0; x <= size.width - 24; x += 4) {
          final y = hl
              ? c.dy
              : c.dy +
                    math.sin((x - 24) / (size.width - 48) * math.pi * 2) * 10;
          path.lineTo(x, y);
        }
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w
            ..strokeCap = hl ? StrokeCap.square : StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = color.withValues(alpha: hl ? opacity : 1),
        );
      case SizePreview.shape:
        final w = value.clamp(0.4, 16.0);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: size.width * 0.5, height: 34),
            const Radius.circular(4),
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = w
            ..color = color,
        );
      case SizePreview.eraser:
        final r = value.clamp(1.0, size.height / 2 - 3);
        canvas.drawCircle(c, r, Paint()..color = const Color(0x22000000));
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = const Color(0x99000000),
        );
      case SizePreview.laser:
        final w = value.clamp(1.0, 24.0);
        final path = Path()..moveTo(size.width * 0.18, c.dy + 8);
        path.quadraticBezierTo(c.dx, c.dy - 18, size.width * 0.82, c.dy + 4);
        Paint p(double width, Color col, [MaskFilter? m]) => Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width
          ..color = col
          ..maskFilter = m;
        canvas.drawPath(
          path,
          p(
            w * 2.4,
            color.withValues(alpha: 0.28),
            const MaskFilter.blur(BlurStyle.normal, 4),
          ),
        );
        canvas.drawPath(path, p(w, color));
        canvas.drawPath(path, p(w * 0.35, Colors.white.withValues(alpha: 0.8)));
    }
  }

  @override
  bool shouldRepaint(_SizePreviewPainter old) =>
      old.value != value ||
      old.color != color ||
      old.kind != kind ||
      old.opacity != opacity;
}

class _Dot extends StatelessWidget {
  const _Dot({
    required this.size,
    required this.color,
    this.square = false,
    this.ring = false,
  });
  final double size;
  final Color color;
  final bool square;
  final bool ring;

  @override
  Widget build(BuildContext context) => Container(
    width: square ? size * 0.7 : size,
    height: size,
    decoration: BoxDecoration(
      color: ring ? null : color,
      border: ring ? Border.all(color: color, width: 1.5) : null,
      borderRadius: BorderRadius.circular(square ? 2 : size),
    ),
  );
}

/// Farbplätze des Werkzeugs (antippen = wählen, „+“ = Platz hinzufügen,
/// lange drücken = entfernen).
class _ColorSlots extends ConsumerWidget {
  const _ColorSlots({required this.colors, required this.index});
  final List<int> colors;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final n = ref.read(toolSettingsProvider.notifier);
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (var i = 0; i < colors.length; i++)
          Tooltip(
            message: colors.length > 1 ? l.removeColorHint : '',
            child: Swatch(
              color: colors[i],
              size: 32,
              selected: i == index,
              onTap: () => n.selectColorIndex(i),
              onLongPress: colors.length > 1
                  ? () {
                      Haptics.medium();
                      n.removeColorAt(i);
                    }
                  : null,
            ),
          ),
        if (colors.length < 8)
          Tooltip(
            message: l.addColor,
            child: GestureDetector(
              onTap: () {
                Haptics.selection();
                n.addColor(colors[index.clamp(0, colors.length - 1)]);
              },
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white24, width: 1.5),
                ),
                child: const Icon(LucideIcons.plus, size: 16),
              ),
            ),
          ),
      ],
    );
  }
}

Widget _gap([double h = 4]) => SizedBox(height: h);

// ------------------------------------------- Größe / Farbe (Unterleiste)

/// Nur der Größenregler des aktuellen Werkzeugs.
class _SizePopover extends ConsumerWidget {
  const _SizePopover(this.host);
  final PopoverHost host;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    return switch (t.tool) {
      EditorTool.highlighter => SizeControl(
        title: l.thickness,
        values: t.highlighterWidths,
        index: t.highlighterWidthIndex,
        min: 2,
        max: 48,
        color: Color(t.highlighterColor),
        opacity: t.highlighterOpacity,
        preview: SizePreview.highlighter,
      ),
      EditorTool.eraser => SizeControl(
        title: l.size,
        values: t.eraserSizes,
        index: t.eraserSizeIndex,
        min: 2,
        max: 60,
        color: EditorColors.icon,
        preview: SizePreview.eraser,
        diameter: true,
      ),
      EditorTool.shape => SizeControl(
        title: l.outlineThickness,
        values: t.shapeWidths,
        index: t.shapeWidthIndex,
        min: 0.3,
        max: 16,
        color: Color(t.penColor),
        preview: SizePreview.shape,
      ),
      EditorTool.laser => SizeControl(
        title: l.size,
        values: t.laserSizes,
        index: t.laserSizeIndex,
        min: 2,
        max: 24,
        color: Color(t.laserColor),
        preview: SizePreview.laser,
      ),
      _ => SizeControl(
        title: l.thickness,
        values: t.penWidths,
        index: t.penWidthIndex,
        min: 0.3,
        max: 16,
        color: Color(t.penColor),
        preview: SizePreview.pen,
      ),
    };
  }
}

/// Farbplätze und Palette des aktuellen Werkzeugs.
class _ColorPopover extends ConsumerWidget {
  const _ColorPopover(this.host);
  final PopoverHost host;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);
    final hl = t.tool == EditorTool.highlighter;
    final c = host.controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        PopoverLabel(l.penColors),
        _ColorSlots(
          colors: hl ? t.highlighterColors : t.penColors,
          index: hl ? t.highlighterColorIndex : t.penColorIndex,
        ),
        _gap(6),
        ColorSection(
          title: l.palette,
          current: hl ? t.highlighterColor : t.penColor,
          palette: hl ? kHighlighterPalette : kInkPalette,
          onPick: (color) {
            n.replaceColor(color);
            if (t.tool == EditorTool.text && c.editing != null) {
              c.updateEditingText(color: color);
            }
          },
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ Stift

class _PenPopover extends ConsumerWidget {
  const _PenPopover(this.host);
  final PopoverHost host;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DarkSegmented<PenType>(
          value: t.penType,
          items: [
            for (final p in PenType.values)
              (p, penTypeIcon(p), penTypeLabel(l, p)),
          ],
          onChanged: n.setPenType,
          iconBuilder: (p, color) => PenGlyph(
            penGlyphOf(p),
            size: 22,
            color: color,
            ink: Color(t.penColor),
          ),
        ),
        SizeControl(
          title: l.thickness,
          values: t.penWidths,
          index: t.penWidthIndex,
          min: 0.3,
          max: 16,
          color: Color(t.penColor),
          preview: SizePreview.pen,
        ),
        PopoverLabel(l.penColors),
        _ColorSlots(colors: t.penColors, index: t.penColorIndex),
        _gap(6),
        ColorSection(
          title: l.palette,
          current: t.penColor,
          palette: kInkPalette,
          onPick: n.replaceColor,
        ),
        _gap(8),
        DarkSwitchRow(
          icon: LucideIcons.wandSparkles,
          label: l.holdToShape,
          value: t.holdToShape,
          onChanged: (v) => n.update((s) => s.copyWith(holdToShape: v)),
        ),
        DarkSwitchRow(
          icon: LucideIcons.eraser,
          label: l.scribbleErase,
          value: t.scribbleErase,
          onChanged: (v) => n.update((s) => s.copyWith(scribbleErase: v)),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- Textmarker

class _HighlighterPopover extends ConsumerWidget {
  const _HighlighterPopover(this.host);
  final PopoverHost host;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizeControl(
          title: l.thickness,
          values: t.highlighterWidths,
          index: t.highlighterWidthIndex,
          min: 2,
          max: 48,
          color: Color(t.highlighterColor),
          opacity: t.highlighterOpacity,
          preview: SizePreview.highlighter,
        ),
        PopoverLabel(l.opacity),
        DarkSlider(
          value: t.highlighterOpacity,
          min: 0.15,
          max: 0.8,
          label: '${(t.highlighterOpacity * 100).round()} %',
          onChanged: (v) => n.update((s) => s.copyWith(highlighterOpacity: v)),
        ),
        PopoverLabel(l.penColors),
        _ColorSlots(
          colors: t.highlighterColors,
          index: t.highlighterColorIndex,
        ),
        _gap(6),
        ColorSection(
          title: l.palette,
          current: t.highlighterColor,
          palette: kHighlighterPalette,
          onPick: n.replaceColor,
        ),
        _gap(8),
        DarkSwitchRow(
          icon: LucideIcons.minus,
          label: l.straightLine,
          value: t.highlighterStraight,
          onChanged: (v) => n.update((s) => s.copyWith(highlighterStraight: v)),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Radierer

class _EraserPopover extends ConsumerWidget {
  const _EraserPopover(this.host);
  final PopoverHost host;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);
    final inkMode = t.eraserMode != EraserMode.object;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DarkSegmented<EraserMode>(
          value: t.eraserMode,
          items: [
            (EraserMode.area, LucideIcons.eraser, l.eraserArea),
            (EraserMode.stroke, LucideIcons.spline, l.eraserStroke),
            (EraserMode.object, LucideIcons.shapes, l.eraserObject),
          ],
          onChanged: n.setEraserMode,
        ),
        SizeControl(
          title: l.size,
          values: t.eraserSizes,
          index: t.eraserSizeIndex,
          min: 2,
          max: 60,
          color: EditorColors.icon,
          preview: SizePreview.eraser,
          diameter: true,
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          child: inkMode
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PopoverLabel(l.erases),
                    DarkSwitchRow(
                      icon: LucideIcons.pen,
                      label: l.erasePen,
                      value: t.erasePen,
                      onChanged: (v) => n.update(
                        (s) => s.copyWith(
                          erasePen: v,
                          eraseHighlighter: v ? s.eraseHighlighter : true,
                        ),
                      ),
                    ),
                    DarkSwitchRow(
                      icon: LucideIcons.highlighter,
                      label: l.toolHighlighter,
                      value: t.eraseHighlighter,
                      onChanged: (v) => n.update(
                        (s) => s.copyWith(
                          eraseHighlighter: v,
                          erasePen: v ? s.erasePen : true,
                        ),
                      ),
                    ),
                  ],
                )
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    l.eraserObjectHint,
                    style: const TextStyle(
                      fontSize: 13,
                      color: EditorColors.textMuted,
                    ),
                  ),
                ),
        ),
        _gap(12),
        _ActionRow(
          icon: LucideIcons.trash2,
          label: l.clearPage,
          danger: true,
          onTap: () {
            host.close();
            host.clearPage();
          },
        ),
      ],
    );
  }
}

/// Zeile wie ein Menüeintrag.
class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = !enabled
        ? EditorColors.textMuted.withValues(alpha: 0.4)
        : danger
        ? EditorColors.danger
        : EditorColors.text;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: enabled
            ? () {
                Haptics.light();
                onTap();
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 18, color: c),
              const SizedBox(width: 12),
              Expanded(
                child: Text(label, style: TextStyle(fontSize: 14.5, color: c)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ Lasso

class _LassoPopover extends StatelessWidget {
  const _LassoPopover(this.host);
  final PopoverHost host;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = host.controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l.lassoHint,
          style: const TextStyle(fontSize: 13, color: EditorColors.textMuted),
        ),
        _gap(10),
        _ActionRow(
          icon: LucideIcons.squareDashedMousePointer,
          label: l.selectAll,
          onTap: () {
            final id = host.currentPageId();
            if (id != null) c.selectAll(id);
            host.close();
          },
        ),
        _ActionRow(
          icon: LucideIcons.clipboardPaste,
          label: l.paste,
          enabled: c.hasClipboard,
          onTap: () {
            host.close();
            host.paste();
          },
        ),
      ],
    );
  }
}

// ----------------------------------------------------------------- Formen

class _ShapePopover extends ConsumerWidget {
  const _ShapePopover(this.host);
  final PopoverHost host;

  static const _fills = <int>[
    0xFFFFF1A8,
    0xFFCDF3C4,
    0xFFC9E6FB,
    0xFFFFD3E2,
    0xFFE3D5FF,
    0xFFFFFFFF,
    0xFF1D1D1F,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);
    final sel = host.controller.selection;
    final hasShapes = sel.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.25,
          children: [
            for (final s in ShapeTool.values)
              Tooltip(
                message: shapeLabel(l, s),
                child: ToggleChip(
                  selected: t.shapeTool == s,
                  width: double.infinity,
                  onTap: () => n.update((x) => x.copyWith(shapeTool: s)),
                  child: Icon(shapeIcon(s), size: 20),
                ),
              ),
          ],
        ),
        _gap(6),
        Text(
          t.shapeTool == ShapeTool.auto ? l.shapeAutoHint : l.shapeDragHint,
          style: const TextStyle(fontSize: 12.5, color: EditorColors.textMuted),
        ),
        SizeControl(
          title: l.outlineThickness,
          values: t.shapeWidths,
          index: t.shapeWidthIndex,
          min: 0.3,
          max: 16,
          color: Color(t.penColor),
          preview: SizePreview.shape,
        ),
        ColorSection(
          title: l.outline,
          current: t.penColor,
          palette: kInkPalette,
          onPick: n.replaceColor,
        ),
        PopoverLabel(l.fill),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            Tooltip(
              message: l.noFill,
              child: GestureDetector(
                onTap: () {
                  Haptics.selection();
                  n.update((s) => s.copyWith(shapeFill: 0));
                  if (hasShapes) host.controller.fillSelection(0);
                },
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: t.shapeFill == 0 ? Colors.white : Colors.white38,
                      width: 2,
                    ),
                  ),
                  child: const Icon(LucideIcons.slash, size: 14),
                ),
              ),
            ),
            for (final f in _fills)
              Swatch(
                color: f,
                selected: t.shapeFill == f,
                onTap: () {
                  n.update((s) => s.copyWith(shapeFill: f));
                  if (hasShapes) host.controller.fillSelection(f);
                },
              ),
          ],
        ),
        _gap(8),
        DarkSwitchRow(
          icon: LucideIcons.wandSparkles,
          label: l.holdToShape,
          value: t.holdToShape,
          onChanged: (v) => n.update((s) => s.copyWith(holdToShape: v)),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------- Text

class _TextPopover extends ConsumerWidget {
  const _TextPopover(this.host);
  final PopoverHost host;

  static const _backgrounds = <int>[
    0xFFFFF3B0,
    0xFFD9F5D0,
    0xFFD6ECFF,
    0xFFFFDDE8,
    0xFFFFFFFF,
    0xFF2B2B30,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);
    final c = host.controller;

    // Änderungen gelten auch für die gerade bearbeitete Textbox.
    void apply(
      ToolSettings Function(ToolSettings) change, {
      double? fontSize,
      bool? bold,
      bool? italic,
      bool? underline,
      int? align,
      TextFont? font,
      int? background,
      int? color,
    }) {
      n.update(change);
      if (c.editing != null) {
        c.updateEditingText(
          fontSize: fontSize,
          bold: bold,
          italic: italic,
          underline: underline,
          align: align,
          font: font,
          background: background,
          color: color,
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DarkSegmented<TextFont>(
          value: t.textFont,
          items: [for (final f in TextFont.values) (f, null, _fontLabel(l, f))],
          onChanged: (f) => apply((s) => s.copyWith(textFont: f), font: f),
        ),
        PopoverLabel(l.size),
        Row(
          children: [
            for (var i = 0; i < kTextSizes.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: ToggleChip(
                  selected: t.textSize == kTextSizes[i],
                  width: double.infinity,
                  onTap: () => apply(
                    (s) => s.copyWith(textSize: kTextSizes[i]),
                    fontSize: kTextSizes[i],
                  ),
                  child: Text(
                    '${kTextSizes[i].round()}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ),
            ],
          ],
        ),
        PopoverLabel(l.style),
        Row(
          children: [
            ToggleChip(
              tooltip: l.bold,
              selected: t.textBold,
              onTap: () => apply(
                (s) => s.copyWith(textBold: !t.textBold),
                bold: !t.textBold,
              ),
              child: const Icon(LucideIcons.bold),
            ),
            const SizedBox(width: 6),
            ToggleChip(
              tooltip: l.italic,
              selected: t.textItalic,
              onTap: () => apply(
                (s) => s.copyWith(textItalic: !t.textItalic),
                italic: !t.textItalic,
              ),
              child: const Icon(LucideIcons.italic),
            ),
            const SizedBox(width: 6),
            ToggleChip(
              tooltip: l.underline,
              selected: t.textUnderline,
              onTap: () => apply(
                (s) => s.copyWith(textUnderline: !t.textUnderline),
                underline: !t.textUnderline,
              ),
              child: const Icon(LucideIcons.underline),
            ),
            const Spacer(),
            for (final (i, icon) in const [
              (0, LucideIcons.alignLeft),
              (1, LucideIcons.alignCenter),
              (2, LucideIcons.alignRight),
            ]) ...[
              const SizedBox(width: 6),
              ToggleChip(
                tooltip: l.alignment,
                selected: t.textAlign == i,
                onTap: () => apply((s) => s.copyWith(textAlign: i), align: i),
                child: Icon(icon),
              ),
            ],
          ],
        ),
        _gap(6),
        ColorSection(
          current: t.penColor,
          palette: kInkPalette,
          onPick: (col) {
            n.replaceColor(col);
            if (c.editing != null) c.updateEditingText(color: col);
          },
        ),
        PopoverLabel(l.textBackground),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            Tooltip(
              message: l.noFill,
              child: GestureDetector(
                onTap: () =>
                    apply((s) => s.copyWith(textBackground: 0), background: 0),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: t.textBackground == 0
                          ? Colors.white
                          : Colors.white38,
                      width: 2,
                    ),
                  ),
                  child: const Icon(LucideIcons.slash, size: 14),
                ),
              ),
            ),
            for (final b in _backgrounds)
              Swatch(
                color: b,
                selected: t.textBackground == b,
                onTap: () =>
                    apply((s) => s.copyWith(textBackground: b), background: b),
              ),
          ],
        ),
        _gap(10),
        Text(
          l.textToolHint,
          style: const TextStyle(fontSize: 12.5, color: EditorColors.textMuted),
        ),
      ],
    );
  }

  static String _fontLabel(AppLocalizations l, TextFont f) => switch (f) {
    TextFont.sans => l.fontSans,
    TextFont.serif => l.fontSerif,
    TextFont.mono => l.fontMono,
    TextFont.rounded => l.fontRounded,
  };
}

// ------------------------------------------------------------ Laserpointer

class _LaserPopover extends ConsumerWidget {
  const _LaserPopover(this.host);
  final PopoverHost host;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l.laserHint,
          style: const TextStyle(fontSize: 13, color: EditorColors.textMuted),
        ),
        PopoverLabel(l.color),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            for (final c in kLaserPalette)
              Swatch(
                color: c,
                size: 32,
                selected: t.laserColor == c,
                onTap: () => n.update((s) => s.copyWith(laserColor: c)),
              ),
          ],
        ),
        SizeControl(
          title: l.size,
          values: t.laserSizes,
          index: t.laserSizeIndex,
          min: 2,
          max: 24,
          color: Color(t.laserColor),
          preview: SizePreview.laser,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Sticker

enum _StickerTab { recent, favorites, marks, faces, notes, deco, custom }

class _StickerPopover extends ConsumerStatefulWidget {
  const _StickerPopover(this.host);
  final PopoverHost host;

  @override
  ConsumerState<_StickerPopover> createState() => _StickerPopoverState();
}

class _StickerPopoverState extends ConsumerState<_StickerPopover> {
  _StickerTab? _tab;

  _StickerTab _initialTab(StickerState s) =>
      s.recent.isNotEmpty ? _StickerTab.recent : _StickerTab.marks;

  Future<void> _insert(String id) async {
    final host = widget.host;
    final pageId = host.currentPageId();
    if (pageId == null) return;
    final store = ref.read(stickerStoreProvider.notifier);
    final custom = ref.read(stickerStoreProvider).customById(id);
    Haptics.medium();
    if (custom != null) {
      await host.controller.insertImage(pageId, custom.png);
    } else {
      final def = stickerById(id);
      if (def == null) return;
      host.controller.insertSticker(pageId, id, aspect: def.aspect);
    }
    store.used(id);
    // Zum Verschieben/Drehen gleich das Lasso aktivieren.
    ref.read(toolSettingsProvider.notifier).selectTool(EditorTool.lasso);
    host.close();
  }

  Future<void> _addCustom() async {
    final bytes = await pickImage();
    if (bytes == null || !mounted) return;
    final ok = await ref.read(stickerStoreProvider.notifier).addCustom(bytes);
    if (!mounted) return;
    if (ok) {
      Haptics.medium();
      setState(() => _tab = _StickerTab.custom);
    } else {
      showToast(context, AppLocalizations.of(context).imageInsertFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(stickerStoreProvider);
    final tab = _tab ?? _initialTab(s);

    final ids = switch (tab) {
      _StickerTab.recent => s.recent,
      _StickerTab.favorites => s.favorites,
      _StickerTab.custom => [for (final c in s.custom) c.id],
      _ => [
        for (final d in kStickers)
          if (d.category.name == tab.name) d.id,
      ],
    };
    // Gelöschte eigene Sticker nicht mehr anzeigen.
    final visible = [
      for (final id in ids)
        if (stickerById(id) != null || s.customById(id) != null) id,
    ];

    String label(_StickerTab t) => switch (t) {
      _StickerTab.recent => l.stickersRecent,
      _StickerTab.favorites => l.favorites,
      _StickerTab.marks => l.stickerMarks,
      _StickerTab.faces => l.stickerFaces,
      _StickerTab.notes => l.stickerNotes,
      _StickerTab.deco => l.stickerDeco,
      _StickerTab.custom => l.stickerCustom,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 32,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final t in _StickerTab.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: GestureDetector(
                    onTap: () {
                      Haptics.selection();
                      setState(() => _tab = t);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: t == tab
                            ? EditorColors.accent.withValues(alpha: 0.85)
                            : Colors.white.withValues(alpha: 0.07),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        label(t),
                        style: TextStyle(
                          fontSize: 13,
                          color: t == tab ? Colors.white : EditorColors.text,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        _gap(12),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 300),
          child: visible.isEmpty && tab != _StickerTab.custom
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Text(
                    l.noStickersYet,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: EditorColors.textMuted),
                  ),
                )
              : GridView.count(
                  crossAxisCount: 4,
                  shrinkWrap: true,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  children: [
                    if (tab == _StickerTab.custom)
                      Tooltip(
                        message: l.addCustomSticker,
                        child: GestureDetector(
                          onTap: _addCustom,
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.white24,
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(LucideIcons.imagePlus, size: 22),
                          ),
                        ),
                      ),
                    for (final id in visible)
                      _StickerTile(
                        id: id,
                        custom: s.customById(id),
                        favorite: s.favorites.contains(id),
                        onTap: () => _insert(id),
                        onLongPress: () {
                          Haptics.medium();
                          ref
                              .read(stickerStoreProvider.notifier)
                              .toggleFavorite(id);
                        },
                        onDelete: s.customById(id) != null
                            ? () => ref
                                  .read(stickerStoreProvider.notifier)
                                  .removeCustom(id)
                            : null,
                      ),
                  ],
                ),
        ),
        _gap(10),
        Text(
          l.stickerHint,
          style: const TextStyle(fontSize: 12, color: EditorColors.textMuted),
        ),
      ],
    );
  }
}

class _StickerTile extends StatelessWidget {
  const _StickerTile({
    required this.id,
    required this.custom,
    required this.favorite,
    required this.onTap,
    required this.onLongPress,
    this.onDelete,
  });

  final String id;
  final CustomSticker? custom;
  final bool favorite;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFFBF8F1),
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.all(8),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (custom != null)
              Image.memory(custom!.png, fit: BoxFit.contain)
            else
              CustomPaint(painter: _StickerPreview(id)),
            if (favorite)
              const Positioned(
                right: -4,
                top: -4,
                child: Icon(
                  Icons.star_rounded,
                  size: 16,
                  color: Color(0xFFFFB020),
                ),
              ),
            if (onDelete != null)
              Positioned(
                left: -6,
                top: -6,
                child: GestureDetector(
                  onTap: onDelete,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(
                      color: Color(0xCC000000),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      LucideIcons.x,
                      size: 12,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StickerPreview extends CustomPainter {
  _StickerPreview(this.id);
  final String id;

  @override
  void paint(Canvas canvas, Size size) {
    final def = stickerById(id);
    final aspect = def?.aspect ?? 1;
    var w = size.width, h = size.width / aspect;
    if (h > size.height) {
      h = size.height;
      w = h * aspect;
    }
    paintSticker(
      canvas,
      id,
      Rect.fromCenter(center: size.center(Offset.zero), width: w, height: h),
    );
  }

  @override
  bool shouldRepaint(_StickerPreview old) => old.id != id;
}

// ------------------------------------------------------------------- Mehr

class _MorePopover extends ConsumerWidget {
  const _MorePopover(this.host);
  final PopoverHost host;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DarkSwitchRow(
          icon: LucideIcons.hand,
          label: l.toolHand,
          value: t.tool == EditorTool.hand,
          onChanged: (v) => n.selectTool(v ? EditorTool.hand : EditorTool.pen),
        ),
        DarkSwitchRow(
          icon: LucideIcons.lock,
          label: l.readOnly,
          value: t.readOnly,
          onChanged: n.setReadOnly,
        ),
        DarkSwitchRow(
          icon: LucideIcons.pointer,
          label: l.fingerDrawing,
          value: t.fingerDrawing,
          onChanged: n.setFingerDrawing,
        ),
        PopoverLabel(l.configureToolbar),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final item in kToolbarOrder)
              if (!item.required)
                Tooltip(
                  message: toolbarItemLabel(l, item),
                  child: ToggleChip(
                    selected: !t.hiddenTools.contains(item.name),
                    onTap: () => n.setToolVisible(
                      item,
                      t.hiddenTools.contains(item.name),
                    ),
                    child: Icon(toolbarItemIcon(item, t)),
                  ),
                ),
          ],
        ),
        _gap(10),
        _ActionRow(
          icon: LucideIcons.chevronsUp,
          label: l.hideToolbar,
          onTap: () {
            host.close();
            host.toggleToolbars();
          },
        ),
        _ActionRow(
          icon: LucideIcons.keyboard,
          label: l.keyboardShortcuts,
          onTap: () {
            host.close();
            host.showShortcuts();
          },
        ),
      ],
    );
  }
}

String toolbarItemLabel(AppLocalizations l, ToolbarItem i) => switch (i) {
  ToolbarItem.pen => l.toolPen,
  ToolbarItem.highlighter => l.toolHighlighter,
  ToolbarItem.eraser => l.toolEraser,
  ToolbarItem.lasso => l.toolLasso,
  ToolbarItem.shape => l.toolShapes,
  ToolbarItem.image => l.toolImage,
  ToolbarItem.text => l.toolText,
  ToolbarItem.elements => l.toolElements,
  ToolbarItem.laser => l.toolLaser,
  ToolbarItem.hand => l.toolHand,
};

IconData toolbarItemIcon(ToolbarItem i, ToolSettings t) => switch (i) {
  ToolbarItem.pen => penTypeIcon(t.penType),
  ToolbarItem.highlighter => LucideIcons.highlighter,
  ToolbarItem.eraser => LucideIcons.eraser,
  ToolbarItem.lasso => LucideIcons.lasso,
  ToolbarItem.shape => LucideIcons.shapes,
  ToolbarItem.image => LucideIcons.image,
  ToolbarItem.text => LucideIcons.type,
  ToolbarItem.elements => LucideIcons.sticker,
  ToolbarItem.laser => LucideIcons.wand,
  ToolbarItem.hand => LucideIcons.hand,
};

/// Reihenfolge der Werkzeuge in der Kopfleiste. Der Textmarker gehört zur
/// Stiftgruppe und hat keinen eigenen Knopf.
const kToolbarOrder = <ToolbarItem>[
  ToolbarItem.lasso,
  ToolbarItem.pen,
  ToolbarItem.eraser,
  ToolbarItem.text,
  ToolbarItem.elements,
  ToolbarItem.image,
  ToolbarItem.shape,
  ToolbarItem.laser,
  ToolbarItem.hand,
];

/// Werkzeug, das ein Leisteneintrag auswählt (null = Aktion/Popover).
EditorTool? toolOf(ToolbarItem i) => switch (i) {
  ToolbarItem.pen => EditorTool.pen,
  ToolbarItem.highlighter => EditorTool.highlighter,
  ToolbarItem.eraser => EditorTool.eraser,
  ToolbarItem.lasso => EditorTool.lasso,
  ToolbarItem.shape => EditorTool.shape,
  ToolbarItem.text => EditorTool.text,
  ToolbarItem.laser => EditorTool.laser,
  ToolbarItem.hand => EditorTool.hand,
  ToolbarItem.image || ToolbarItem.elements => null,
};

/// Kleine Hilfsfunktion für Popover-Positionen.
double clampPopoverLeft(double anchorX, double width, double viewWidth) =>
    math.max(8, math.min(anchorX - width / 2, viewWidth - width - 8));
