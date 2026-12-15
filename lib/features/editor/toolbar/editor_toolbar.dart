import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../library/widgets/popover_menu.dart';
import '../editor_controller.dart';
import '../ink/stroke.dart';
import '../tool_settings.dart';
import 'panels.dart';
import 'tool_icons.dart';

const kTopBarHeight = 52.0;

/// Obere Werkzeugleiste: Zurück & Titel links, Werkzeuge in der Mitte,
/// Widerrufen/Wiederholen und Menü rechts.
class EditorTopBar extends ConsumerWidget {
  const EditorTopBar({
    super.key,
    required this.controller,
    required this.title,
    required this.onBack,
    required this.onRename,
    required this.onAddPage,
    required this.onFit,
    required this.onCollapse,
  });

  final EditorController controller;
  final String title;
  final VoidCallback onBack;
  final VoidCallback onRename;
  final VoidCallback onAddPage;
  final VoidCallback onFit;
  final VoidCallback onCollapse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final iconColor = context.label;

    void later() {
      Haptics.light();
      showToast(context, l.comingLater);
    }

    Widget tool(EditorTool et, ToolGlyph glyph, Color tint, String label) {
      final selected = t.tool == et;
      return _ToolButton(
        selected: selected,
        tooltip: label,
        onTap: () {
          Haptics.selection();
          n.selectTool(et);
        },
        child: ToolGlyphIcon(glyph: glyph, tint: tint, body: iconColor),
      );
    }

    final tools = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ToolButton(
          selected: false,
          tooltip: l.toolLasso,
          onTap: later,
          child: Icon(
            CupertinoIcons.lasso,
            color: iconColor.withValues(alpha: 0.45),
            size: 22,
          ),
        ),
        tool(
          EditorTool.pen,
          glyphForPen(t.penType),
          Color(t.penColor),
          l.toolPen,
        ),
        tool(
          EditorTool.highlighter,
          ToolGlyph.highlighter,
          Color(t.highlighterColor),
          l.toolHighlighter,
        ),
        tool(
          EditorTool.eraser,
          ToolGlyph.eraser,
          context.accent.withValues(alpha: 0.35),
          l.toolEraser,
        ),
        _ToolButton(
          selected: false,
          tooltip: l.toolShapes,
          onTap: later,
          child: Icon(
            CupertinoIcons.square_on_circle,
            color: iconColor.withValues(alpha: 0.45),
            size: 22,
          ),
        ),
        _ToolButton(
          selected: false,
          tooltip: l.toolText,
          onTap: later,
          child: Icon(
            CupertinoIcons.textformat,
            color: iconColor.withValues(alpha: 0.45),
            size: 22,
          ),
        ),
        _ToolButton(
          selected: false,
          tooltip: l.toolImage,
          onTap: later,
          child: Icon(
            CupertinoIcons.photo,
            color: iconColor.withValues(alpha: 0.45),
            size: 22,
          ),
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        color: context.surface,
        border: Border(
          bottom: BorderSide(color: context.separator, width: 0.5),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: kTopBarHeight,
          child: Row(
            children: [
              CupertinoButton(
                padding: const EdgeInsets.only(left: 10, right: 4),
                onPressed: onBack,
                child: const Icon(CupertinoIcons.back, size: 26),
              ),
              if (wide)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 200),
                  child: GestureDetector(
                    onTap: onRename,
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: tools,
                  ),
                ),
              ),
              ListenableBuilder(
                listenable: controller,
                builder: (context, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _BarIcon(
                      icon: CupertinoIcons.arrow_uturn_left,
                      tooltip: l.undo,
                      onTap: controller.canUndo
                          ? () {
                              Haptics.light();
                              controller.undo();
                            }
                          : null,
                    ),
                    _BarIcon(
                      icon: CupertinoIcons.arrow_uturn_right,
                      tooltip: l.redo,
                      onTap: controller.canRedo
                          ? () {
                              Haptics.light();
                              controller.redo();
                            }
                          : null,
                    ),
                  ],
                ),
              ),
              Builder(
                builder: (ctx) => _BarIcon(
                  icon: CupertinoIcons.ellipsis_circle,
                  tooltip: '',
                  onTap: () => showPopoverMenu(ctx, [
                    MenuAction(
                      label: l.addPage,
                      icon: CupertinoIcons.add,
                      onSelected: onAddPage,
                    ),
                    MenuAction(
                      label: l.fitPage,
                      icon: CupertinoIcons.arrow_down_right_arrow_up_left,
                      onSelected: onFit,
                    ),
                    MenuAction(
                      label: l.rename,
                      icon: CupertinoIcons.pencil,
                      onSelected: onRename,
                    ),
                    MenuAction(
                      label: l.fingerDrawing,
                      icon: CupertinoIcons.hand_raised,
                      checked: t.fingerDrawing,
                      dividerBefore: true,
                      onSelected: () => n.setFingerDrawing(!t.fingerDrawing),
                    ),
                  ]),
                ),
              ),
              _BarIcon(
                icon: CupertinoIcons.chevron_up,
                tooltip: l.hideToolbar,
                onTap: onCollapse,
              ),
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarIcon extends StatelessWidget {
  const _BarIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final button = CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 9),
      minimumSize: const Size(38, 38),
      onPressed: onTap,
      child: Icon(icon, size: 22),
    );
    return tooltip.isEmpty ? button : Tooltip(message: tooltip, child: button);
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.selected,
    required this.onTap,
    required this.child,
    required this.tooltip,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
          width: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? context.accent.withValues(alpha: 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: AnimatedSlide(
            duration: const Duration(milliseconds: 180),
            offset: Offset(0, selected ? -0.04 : 0.06),
            child: child,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

/// Schwebende Leiste unter der Werkzeugleiste: Stiftart, Stärke, Farben.
class ToolOptionsBar extends ConsumerWidget {
  const ToolOptionsBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);

    final children = <Widget>[];
    void divider() => children.add(
      Container(
        width: 1,
        height: 24,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        color: context.separator,
      ),
    );

    switch (t.tool) {
      case EditorTool.pen:
        for (final p in PenType.values) {
          children.add(
            _PenTypeButton(
              type: p,
              selected: t.penType == p,
              color: Color(t.penColor),
              label: _penLabel(l, p),
              onTap: () {
                Haptics.selection();
                n.setPenType(p);
              },
            ),
          );
        }
        divider();
        children.addAll(_widths(context, t, n, l));
        divider();
        children.addAll(_colors(context, t, n, l));
      case EditorTool.highlighter:
        children.addAll(_widths(context, t, n, l));
        divider();
        children.addAll(_colors(context, t, n, l));
      case EditorTool.eraser:
        children.add(
          CupertinoSlidingSegmentedControl<EraserMode>(
            groupValue: t.eraserMode,
            children: {
              EraserMode.stroke: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  l.eraserStroke,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              EraserMode.area: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(l.eraserArea, style: const TextStyle(fontSize: 13)),
              ),
            },
            onValueChanged: (m) {
              if (m == null) return;
              Haptics.selection();
              n.setEraserMode(m);
            },
          ),
        );
        divider();
        children.addAll(_widths(context, t, n, l));
    }

    return PanelSurface(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }

  String _penLabel(AppLocalizations l, PenType p) => switch (p) {
    PenType.fountain => l.penFountain,
    PenType.ballpoint => l.penBallpoint,
    PenType.pencil => l.penPencil,
    PenType.brush => l.penBrush,
  };

  List<Widget> _widths(
    BuildContext context,
    ToolSettings t,
    ToolSettingsNotifier n,
    AppLocalizations l,
  ) {
    final (values, index, min, max, dot) = switch (t.tool) {
      EditorTool.pen => (
        t.penWidths,
        t.penWidthIndex,
        0.4,
        10.0,
        (double w) => (w * 2.4).clamp(3.0, 18.0),
      ),
      EditorTool.highlighter => (
        t.highlighterWidths,
        t.highlighterWidthIndex,
        4.0,
        40.0,
        (double w) => (w * 0.55).clamp(4.0, 20.0),
      ),
      EditorTool.eraser => (
        t.eraserSizes,
        t.eraserSizeIndex,
        3.0,
        60.0,
        (double w) => (w * 0.5).clamp(4.0, 20.0),
      ),
    };
    final color = switch (t.tool) {
      EditorTool.pen => Color(t.penColor),
      EditorTool.highlighter => Color(t.highlighterColor),
      EditorTool.eraser => context.secondaryLabel,
    };
    return [
      for (var i = 0; i < values.length; i++)
        Builder(
          builder: (ctx) => _OptionButton(
            selected: i == index,
            tooltip: '${l.thickness} ${values[i].toStringAsFixed(1)}',
            onTap: () {
              if (i == index) {
                showAnchoredPanel<void>(
                  ctx,
                  width: 280,
                  builder: (_) => WidthSliderPanel(
                    title: l.thickness,
                    value: values[i],
                    min: min,
                    max: max,
                    onChanged: (v) => n.setWidthValue(i, v),
                  ),
                );
              } else {
                Haptics.selection();
                n.selectWidthIndex(i);
              }
            },
            child: Container(
              width: dot(values[i]),
              height: dot(values[i]),
              decoration: BoxDecoration(
                color: t.tool == EditorTool.eraser ? null : color,
                shape: BoxShape.circle,
                border: t.tool == EditorTool.eraser
                    ? Border.all(color: color, width: 1.5)
                    : (color.computeLuminance() > 0.85
                          ? Border.all(color: const Color(0x33000000))
                          : null),
              ),
            ),
          ),
        ),
    ];
  }

  List<Widget> _colors(
    BuildContext context,
    ToolSettings t,
    ToolSettingsNotifier n,
    AppLocalizations l,
  ) {
    final hl = t.tool == EditorTool.highlighter;
    final colors = hl ? t.highlighterColors : t.penColors;
    final index = hl ? t.highlighterColorIndex : t.penColorIndex;
    final palette = hl ? kHighlighterPalette : kInkPalette;
    return [
      for (var i = 0; i < colors.length; i++)
        Builder(
          builder: (ctx) => _OptionButton(
            selected: false,
            tooltip: l.chooseColor,
            onTap: () {
              if (i != index) {
                Haptics.selection();
                n.selectColorIndex(i);
                return;
              }
              showAnchoredPanel<void>(
                ctx,
                builder: (pctx) => Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.chooseColor,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ColorGrid(
                      colors: palette,
                      selected: colors[i],
                      onPick: (c) {
                        n.replaceColor(c);
                        Navigator.of(pctx).pop();
                      },
                    ),
                    if (colors.length > 1) ...[
                      const SizedBox(height: 10),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 34),
                        onPressed: () {
                          n.removeColorAt(i);
                          Navigator.of(pctx).pop();
                        },
                        child: Text(
                          l.removeColor,
                          style: const TextStyle(
                            color: AppColors.destructive,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
            child: ColorDot(
              color: Color(colors[i]),
              selected: i == index,
              size: 28,
            ),
          ),
        ),
      if (colors.length < 8)
        Builder(
          builder: (ctx) => _OptionButton(
            selected: false,
            tooltip: l.addColor,
            onTap: () => showAnchoredPanel<void>(
              ctx,
              builder: (pctx) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.addColor,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ColorGrid(
                    colors: palette,
                    selected: null,
                    onPick: (c) {
                      n.addColor(c);
                      Navigator.of(pctx).pop();
                    },
                  ),
                ],
              ),
            ),
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: context.separator, width: 1.5),
              ),
              child: Icon(
                CupertinoIcons.add,
                size: 16,
                color: context.secondaryLabel,
              ),
            ),
          ),
        ),
    ];
  }
}

class _PenTypeButton extends StatelessWidget {
  const _PenTypeButton({
    required this.type,
    required this.selected,
    required this.color,
    required this.label,
    required this.onTap,
  });

  final PenType type;
  final bool selected;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return _OptionButton(
      selected: selected,
      tooltip: label,
      onTap: onTap,
      child: ToolGlyphIcon(
        glyph: glyphForPen(type),
        tint: color,
        body: context.label,
        size: 24,
      ),
    );
  }
}

class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.selected,
    required this.onTap,
    required this.child,
    required this.tooltip,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 38,
          height: 38,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? context.accent.withValues(alpha: 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: child,
        ),
      ),
    );
  }
}
