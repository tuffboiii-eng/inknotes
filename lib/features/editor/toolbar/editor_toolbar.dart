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

const kTabBarHeight = 42.0;
const kToolRowHeight = 52.0;

/// Farben der Editor-Leisten (eigene Palette: Nachtblau + Blau).
extension EditorChrome on BuildContext {
  Color get chromeNavy =>
      isDark ? const Color(0xFF0E1322) : const Color(0xFF1C2643);
  Color get chromeBlue =>
      isDark ? const Color(0xFF2B4796) : const Color(0xFF3A63D2);
}

// ------------------------------------------------------------------ Tabs

/// Obere Zeile: Start-Knopf und die geöffneten Notizbücher als Tabs.
class EditorTabBar extends ConsumerWidget {
  const EditorTabBar({
    super.key,
    required this.onLibrary,
    required this.onSelect,
    required this.onClose,
    required this.onTabMenu,
  });

  final VoidCallback onLibrary;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onClose;
  final void Function(BuildContext anchor, String id) onTabMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final tabs = ref.watch(openTabsProvider);
    final lib = ref.watch(libraryProvider).value;

    return ColoredBox(
      color: context.chromeNavy,
      child: SizedBox(
        height: kTabBarHeight,
        child: Row(
          children: [
            const SizedBox(width: 8),
            Tooltip(
              message: l.library,
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(40, 36),
                onPressed: onLibrary,
                child: const Icon(
                  CupertinoIcons.house,
                  size: 21,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) {
                  final n = tabs.ids.length.clamp(1, 99);
                  final tabW = ((c.maxWidth - 8) / n).clamp(130.0, 250.0);
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(top: 6),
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
                            onMenu: (anchor) => onTabMenu(anchor, id),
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
                child: const Icon(
                  CupertinoIcons.add,
                  size: 20,
                  color: Colors.white70,
                ),
              ),
            ),
          ],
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
    required this.onMenu,
  });

  final double width;
  final String title;
  final bool active;
  final String closeLabel;
  final VoidCallback onTap;
  final VoidCallback onClose;
  final void Function(BuildContext anchor) onMenu;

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
    final fg = active ? Colors.white : Colors.white.withValues(alpha: 0.62);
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
            onTap: active ? null : widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: widget.width,
              height: kTabBarHeight - 6,
              margin: const EdgeInsets.only(right: 3),
              padding: const EdgeInsets.only(left: 6, right: 2),
              decoration: BoxDecoration(
                color: active
                    ? context.chromeBlue
                    : Colors.white.withValues(alpha: _hover ? 0.10 : 0.0),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(10),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Builder(
                      builder: (anchor) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: active
                            ? () => widget.onMenu(anchor)
                            : widget.onTap,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            children: [
                              Flexible(
                                child: AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 200),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: active
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: fg,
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
                                opacity: active ? 1 : 0,
                                child: const Padding(
                                  padding: EdgeInsets.only(left: 5),
                                  child: Icon(
                                    CupertinoIcons.chevron_down,
                                    size: 12,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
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
                        minimumSize: const Size(30, 30),
                        onPressed: widget.onClose,
                        child: Icon(CupertinoIcons.xmark, size: 13, color: fg),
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

/// Zweite Zeile (blau): links Seitenleiste/Suche, Mitte die Werkzeuge mit
/// gleitender weißer Auswahl, rechts Seite hinzufügen, Teilen und Menü.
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
    required this.onInsertImage,
    required this.onSearch,
    this.searchOpen = false,
  });

  final VoidCallback onInsertImage;
  final VoidCallback onSearch;
  final bool searchOpen;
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
    final compact = width < 700;
    const onBlue = Colors.white;
    final selectedBody = context.chromeNavy;

    void select(EditorTool et) {
      Haptics.selection();
      n.selectTool(et);
    }

    final selectedIndex = switch (t.tool) {
      EditorTool.lasso => 0,
      EditorTool.pen => 1,
      EditorTool.highlighter => 2,
      EditorTool.eraser => 3,
      EditorTool.shape => 4,
      EditorTool.text => 5,
    };
    Color body(int i) => i == selectedIndex ? selectedBody : onBlue;
    Color fg(int i) => i == selectedIndex ? selectedBody : onBlue;

    final items = <(String, Widget, VoidCallback)>[
      (
        l.toolLasso,
        Icon(CupertinoIcons.lasso, color: fg(0), size: 23),
        () => select(EditorTool.lasso),
      ),
      (
        l.toolPen,
        ToolGlyphIcon(
          glyph: glyphForPen(t.penType),
          tint: Color(t.penColor),
          body: body(1),
        ),
        () => select(EditorTool.pen),
      ),
      (
        l.toolHighlighter,
        ToolGlyphIcon(
          glyph: ToolGlyph.highlighter,
          tint: Color(t.highlighterColor),
          body: body(2),
        ),
        () => select(EditorTool.highlighter),
      ),
      (
        l.toolEraser,
        ToolGlyphIcon(
          glyph: ToolGlyph.eraser,
          tint: const Color(0xFFF3A9B6),
          body: body(3),
        ),
        () => select(EditorTool.eraser),
      ),
      (
        l.toolShapes,
        Icon(CupertinoIcons.square_on_circle, color: fg(4), size: 22),
        () => select(EditorTool.shape),
      ),
      (
        l.toolText,
        Icon(CupertinoIcons.textformat, color: fg(5), size: 22),
        () => select(EditorTool.text),
      ),
      (
        l.toolImage,
        Icon(CupertinoIcons.photo, color: onBlue, size: 22),
        () {
          Haptics.light();
          onInsertImage();
        },
      ),
    ];

    final tools = SizedBox(
      width: _slot * items.length,
      height: 42,
      child: Stack(
        children: [
          // Gleitende weiße Auswahl-Markierung
          AnimatedPositioned(
            duration: const Duration(milliseconds: 340),
            curve: Curves.easeOutBack,
            left: selectedIndex * _slot + 2,
            top: 0,
            width: _slot - 4,
            height: 42,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(11),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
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
      color: context.chromeBlue,
      height: kToolRowHeight,
      child: Row(
        children: [
          const SizedBox(width: 6),
          _BarIcon(
            icon: CupertinoIcons.sidebar_left,
            tooltip: l.showPages,
            active: sidebarOpen,
            onTap: onToggleSidebar,
          ),
          _BarIcon(
            icon: CupertinoIcons.search,
            tooltip: l.search,
            active: searchOpen,
            onTap: onSearch,
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: tools,
              ),
            ),
          ),
          if (!compact)
            _BarIcon(
              icon: CupertinoIcons.plus_rectangle_on_rectangle,
              tooltip: l.addPage,
              onTap: onAddPage,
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
          const SizedBox(width: 6),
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
            ? Colors.white.withValues(alpha: 0.22)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
      ),
      child: CupertinoButton(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(38, 38),
        onPressed: onTap,
        child: Icon(
          icon,
          size: 21,
          color: onTap == null ? Colors.white38 : Colors.white,
        ),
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
              scale: selected ? 1.1 : 1.0,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                offset: Offset(0, selected ? -0.04 : 0.04),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------- Widerrufen-Pille

/// Schwebende Pille links oben auf der Zeichenfläche: Widerrufen / Wiederholen.
class UndoRedoPill extends StatelessWidget {
  const UndoRedoPill({super.key, required this.controller});
  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PanelSurface(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Tooltip(
              message: l.undo,
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(40, 40),
                onPressed: controller.canUndo
                    ? () {
                        Haptics.light();
                        controller.undo();
                      }
                    : null,
                child: const Icon(CupertinoIcons.arrow_uturn_left, size: 20),
              ),
            ),
            Tooltip(
              message: l.redo,
              child: CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(40, 40),
                onPressed: controller.canRedo
                    ? () {
                        Haptics.light();
                        controller.redo();
                      }
                    : null,
                child: const Icon(CupertinoIcons.arrow_uturn_right, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

/// Schwebende Leiste unter der Werkzeugleiste: Stiftart, Stärke, Farben.
class ToolOptionsBar extends ConsumerWidget {
  const ToolOptionsBar({
    super.key,
    required this.controller,
    required this.onPaste,
  });

  final EditorController controller;
  final VoidCallback onPaste;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);
    // Farbe/Stil gleich auf die gerade bearbeitete Textbox anwenden.
    void applyColor(int c) {
      if (t.tool == EditorTool.text && controller.editing != null) {
        controller.updateEditingText(color: c);
      }
    }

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
        children.addAll(_colors(context, t, n, l, applyColor));
      case EditorTool.highlighter:
        children.addAll(_widths(context, t, n, l));
        divider();
        children.addAll(_colors(context, t, n, l, applyColor));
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
      case EditorTool.shape:
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Icon(
              CupertinoIcons.wand_stars,
              size: 20,
              color: context.secondaryLabel,
            ),
          ),
        );
        divider();
        children.addAll(_widths(context, t, n, l));
        divider();
        children.addAll(_colors(context, t, n, l, applyColor));
      case EditorTool.text:
        for (var i = 0; i < kTextSizes.length; i++) {
          children.add(
            _OptionButton(
              selected: t.textSizeIndex == i,
              tooltip: '${kTextSizes[i].round()} pt',
              onTap: () {
                Haptics.selection();
                n.selectWidthIndex(i);
                if (controller.editing != null) {
                  controller.updateEditingText(fontSize: kTextSizes[i]);
                }
              },
              child: Text(
                'A',
                style: TextStyle(
                  fontSize: 12.0 + i * 5,
                  fontWeight: FontWeight.w600,
                  color: context.label,
                ),
              ),
            ),
          );
        }
        children.add(
          _OptionButton(
            selected: t.textBold,
            tooltip: l.bold,
            onTap: () {
              Haptics.selection();
              n.setTextBold(!t.textBold);
              if (controller.editing != null) {
                controller.updateEditingText(bold: !t.textBold);
              }
            },
            child: Text(
              'B',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: context.label,
              ),
            ),
          ),
        );
        divider();
        children.addAll(_colors(context, t, n, l, applyColor));
      case EditorTool.lasso:
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
            child: Text(
              l.lassoHint,
              style: TextStyle(fontSize: 13.5, color: context.secondaryLabel),
            ),
          ),
        );
        if (controller.hasClipboard) {
          divider();
          children.add(
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 36),
              onPressed: onPaste,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(CupertinoIcons.doc_on_clipboard, size: 18),
                  const SizedBox(width: 6),
                  Text(l.paste, style: const TextStyle(fontSize: 14)),
                ],
              ),
            ),
          );
        }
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
      EditorTool.pen ||
      EditorTool.shape ||
      EditorTool.lasso ||
      EditorTool.text => (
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
      EditorTool.highlighter => Color(t.highlighterColor),
      EditorTool.eraser => context.secondaryLabel,
      _ => Color(t.penColor),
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
            child: t.tool == EditorTool.eraser
                ? Container(
                    width: dot(values[i]),
                    height: dot(values[i]),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: color, width: 1.5),
                    ),
                  )
                : Transform.rotate(
                    angle: -0.6,
                    child: Container(
                      width: 24,
                      height: (dot(values[i]) * 0.55).clamp(1.5, 11.0),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(6),
                        border: color.computeLuminance() > 0.85
                            ? Border.all(color: const Color(0x33000000))
                            : null,
                      ),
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
    void Function(int color) applied,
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
                applied(colors[i]);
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
                        applied(c);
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
            child: _SwatchWithChevron(
              color: Color(colors[i]),
              selected: i == index,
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
                      applied(c);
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

/// Farbkreis; der ausgewählte trägt einen kleinen Pfeil (antippen = Farbe ändern).
class _SwatchWithChevron extends StatelessWidget {
  const _SwatchWithChevron({required this.color, required this.selected});
  final Color color;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final light = color.computeLuminance() > 0.6;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected
              ? context.accent
              : (light ? const Color(0x33000000) : Colors.transparent),
          width: selected ? 2.5 : 1,
        ),
      ),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 160),
        opacity: selected ? 1 : 0,
        child: Icon(
          CupertinoIcons.chevron_down,
          size: 12,
          color: light ? Colors.black87 : Colors.white,
        ),
      ),
    );
  }
}
