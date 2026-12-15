import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../library/widgets/popover_menu.dart';
import '../../../data/library_repository.dart';
import '../../../data/providers.dart';
import '../editor_controller.dart';
import '../open_tabs.dart';
import '../ink/stroke.dart';
import '../tool_settings.dart';
import 'panels.dart';
import 'tool_icons.dart';

const kTabBarHeight = 40.0;
const kToolRowHeight = 50.0;

// ------------------------------------------------------------------ Tabs

/// Obere Zeile: Bibliothek-Knopf und die geöffneten Notizbücher als Tabs.
class EditorTabBar extends ConsumerWidget {
  const EditorTabBar({
    super.key,
    required this.onLibrary,
    required this.onSelect,
    required this.onClose,
  });

  final VoidCallback onLibrary;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final tabs = ref.watch(openTabsProvider);
    final lib = ref.watch(libraryProvider).value;
    final bg = context.isDark
        ? const Color(0xFF0C0C0E)
        : const Color(0xFFE4E5EA);

    return ColoredBox(
      color: bg,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: kTabBarHeight,
          child: Row(
            children: [
              const SizedBox(width: 6),
              Tooltip(
                message: l.library,
                child: CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(40, 36),
                  onPressed: onLibrary,
                  child: const Icon(CupertinoIcons.square_grid_2x2, size: 21),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final n = tabs.ids.length.clamp(1, 99);
                    final tabW = ((c.maxWidth - 8) / n).clamp(120.0, 240.0);
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.only(top: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final id in tabs.ids)
                            _Tab(
                              key: ValueKey(id),
                              width: tabW,
                              title: _titleOf(lib, id, l),
                              active: id == tabs.active,
                              closeLabel: l.closeTab,
                              onTap: () => onSelect(id),
                              onClose: () => onClose(id),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Tooltip(
                message: l.library,
                child: CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size(40, 36),
                  onPressed: onLibrary,
                  child: const Icon(CupertinoIcons.add, size: 21),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _titleOf(LibrarySnapshot? lib, String id, AppLocalizations l) {
    if (lib == null) return '';
    for (final n in lib.notebooks) {
      if (n.id == id) return n.title;
    }
    return l.untitledNotebook;
  }
}

class _Tab extends StatefulWidget {
  const _Tab({
    super.key,
    required this.width,
    required this.title,
    required this.active,
    required this.closeLabel,
    required this.onTap,
    required this.onClose,
  });

  final double width;
  final String title;
  final bool active;
  final String closeLabel;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> with SingleTickerProviderStateMixin {
  // Einblend-Animation beim Öffnen eines Tabs
  late final AnimationController _appear = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  )..forward();
  bool _hover = false;

  @override
  void dispose() {
    _appear.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.active;
    final curved = CurvedAnimation(parent: _appear, curve: Curves.easeOutCubic);
    return SizeTransition(
      sizeFactor: curved,
      axis: Axis.horizontal,
      child: FadeTransition(
        opacity: curved,
        child: MouseRegion(
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: widget.width,
              height: kTabBarHeight - 5,
              margin: const EdgeInsets.only(right: 2),
              padding: const EdgeInsets.only(left: 12, right: 4),
              decoration: BoxDecoration(
                color: active
                    ? context.surface
                    : (_hover
                          ? context.surface.withValues(alpha: 0.45)
                          : Colors.transparent),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(10),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 200),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                        color: active ? context.label : context.secondaryLabel,
                      ),
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 160),
                    opacity: active || _hover ? 1 : 0.0,
                    child: Tooltip(
                      message: widget.closeLabel,
                      child: CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(28, 28),
                        onPressed: widget.onClose,
                        child: Icon(
                          CupertinoIcons.xmark,
                          size: 13,
                          color: context.secondaryLabel,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------- Werkzeuge

/// Zweite Zeile: Seitenleiste, Titel, Werkzeuge (mit gleitender Auswahl),
/// Teilen, Widerrufen/Wiederholen, Menü.
class EditorToolRow extends ConsumerWidget {
  const EditorToolRow({
    super.key,
    required this.controller,
    required this.title,
    required this.sidebarOpen,
    required this.onToggleSidebar,
    required this.onRename,
    required this.onAddPage,
    required this.onInsertPdf,
    required this.onFit,
    required this.onShare,
    required this.onCollapse,
  });

  final EditorController controller;
  final String title;
  final bool sidebarOpen;
  final VoidCallback onToggleSidebar;
  final VoidCallback onRename;
  final VoidCallback onAddPage;
  final VoidCallback onInsertPdf;
  final VoidCallback onFit;
  final void Function(BuildContext anchor) onShare;
  final VoidCallback onCollapse;

  static const _slot = 46.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 820;
    final iconColor = context.label;
    final dim = iconColor.withValues(alpha: 0.42);

    void later() {
      Haptics.light();
      showToast(context, l.comingLater);
    }

    void select(EditorTool et) {
      Haptics.selection();
      n.selectTool(et);
    }

    final items = <(String, Widget, VoidCallback)>[
      (l.toolLasso, Icon(CupertinoIcons.lasso, color: dim, size: 22), later),
      (
        l.toolPen,
        ToolGlyphIcon(
          glyph: glyphForPen(t.penType),
          tint: Color(t.penColor),
          body: iconColor,
        ),
        () => select(EditorTool.pen),
      ),
      (
        l.toolHighlighter,
        ToolGlyphIcon(
          glyph: ToolGlyph.highlighter,
          tint: Color(t.highlighterColor),
          body: iconColor,
        ),
        () => select(EditorTool.highlighter),
      ),
      (
        l.toolEraser,
        ToolGlyphIcon(
          glyph: ToolGlyph.eraser,
          tint: context.accent.withValues(alpha: 0.35),
          body: iconColor,
        ),
        () => select(EditorTool.eraser),
      ),
      (
        l.toolShapes,
        Icon(CupertinoIcons.square_on_circle, color: dim, size: 22),
        later,
      ),
      (
        l.toolText,
        Icon(CupertinoIcons.textformat, color: dim, size: 22),
        later,
      ),
      (l.toolImage, Icon(CupertinoIcons.photo, color: dim, size: 22), later),
    ];
    final selectedIndex = switch (t.tool) {
      EditorTool.pen => 1,
      EditorTool.highlighter => 2,
      EditorTool.eraser => 3,
    };

    final tools = SizedBox(
      width: _slot * items.length,
      height: 42,
      child: Stack(
        children: [
          // Gleitende Auswahl-Markierung
          AnimatedPositioned(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutBack,
            left: selectedIndex * _slot + 2,
            top: 0,
            width: _slot - 4,
            height: 42,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: context.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < items.length; i++)
                _ToolButton(
                  width: _slot,
                  selected: i == selectedIndex,
                  tooltip: items[i].$1,
                  onTap: items[i].$3,
                  child: items[i].$2,
                ),
            ],
          ),
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: context.surface,
        border: Border(
          bottom: BorderSide(color: context.separator, width: 0.5),
        ),
      ),
      height: kToolRowHeight,
      child: Row(
        children: [
          const SizedBox(width: 4),
          _BarIcon(
            icon: CupertinoIcons.sidebar_left,
            tooltip: l.showPages,
            active: sidebarOpen,
            onTap: onToggleSidebar,
          ),
          if (wide)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: (width - 640).clamp(80, 220),
              ),
              child: GestureDetector(
                onTap: onRename,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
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
              icon: CupertinoIcons.square_arrow_up,
              tooltip: l.share,
              onTap: () => onShare(ctx),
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
                  label: l.insertPdf,
                  icon: CupertinoIcons.doc_text,
                  onSelected: onInsertPdf,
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
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _BarIcon extends StatelessWidget {
  const _BarIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final button = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.symmetric(horizontal: 1),
      decoration: BoxDecoration(
        color: active
            ? context.accent.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
      ),
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(38, 38),
        onPressed: onTap,
        child: Icon(icon, size: 21),
      ),
    );
    return tooltip.isEmpty ? button : Tooltip(message: tooltip, child: button);
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.width,
    required this.selected,
    required this.onTap,
    required this.child,
    required this.tooltip,
  });

  final double width;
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
        child: SizedBox(
          width: width,
          height: 42,
          child: Center(
            // Ausgewähltes Werkzeug „hebt sich“ leicht an und wird etwas größer.
            child: AnimatedScale(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              scale: selected ? 1.12 : 1.0,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                offset: Offset(0, selected ? -0.06 : 0.04),
                child: child,
              ),
            ),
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
