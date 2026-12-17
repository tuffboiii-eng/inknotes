import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../editor_controller.dart';
import '../ink/stroke.dart';
import '../accessories/accessory_state.dart';
import '../tool_settings.dart';
import 'color_picker.dart';
import 'editor_theme.dart';
import 'pen_glyph.dart';
import 'tool_popovers.dart';

/// Obere Navigationsleiste (nachtblau): Bibliothek, Seitenübersicht, Titel
/// mit Notizbuch-Menü, Suche, Widerrufen/Wiederholen, Seiten, Teilen, Mehr.
class EditorNavBar extends StatelessWidget {
  const EditorNavBar({
    super.key,
    required this.controller,
    required this.title,
    required this.sidebarOpen,
    required this.searchOpen,
    required this.moreOpen,
    required this.moreKey,
    required this.onLibrary,
    required this.onToggleSidebar,
    required this.onTitleMenu,
    required this.onSearch,
    required this.onPageMenu,
    this.onScan,
    required this.onShare,
    required this.onMore,
    this.tools,
  });

  final EditorController controller;
  final String title;
  final bool sidebarOpen;
  final bool searchOpen;
  final bool moreOpen;
  final GlobalKey moreKey;
  final VoidCallback onLibrary;
  final VoidCallback onToggleSidebar;
  final void Function(BuildContext anchor) onTitleMenu;
  final VoidCallback onSearch;
  final void Function(BuildContext anchor) onPageMenu;

  /// Dokument scannen (Kamera); null blendet den Knopf aus.
  final VoidCallback? onScan;
  final void Function(BuildContext anchor) onShare;
  final VoidCallback onMore;

  /// Werkzeuge mittig in der Leiste (breite Ansicht); null = Titel mittig,
  /// die Werkzeuge stehen dann in einer eigenen Zeile darunter.
  final Widget? tools;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final narrow = MediaQuery.sizeOf(context).width < 600;
    if (tools != null) return _withTools(context, l);
    return Container(
      height: EditorMetrics.navHeight,
      color: EditorColors.nav,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          BarButton(
            icon: LucideIcons.house,
            tooltip: l.library,
            onTap: onLibrary,
          ),
          BarButton(
            icon: LucideIcons.panelLeft,
            tooltip: l.showPages,
            active: sidebarOpen,
            onTap: onToggleSidebar,
          ),
          if (!narrow)
            BarButton(
              icon: LucideIcons.search,
              tooltip: l.search,
              active: searchOpen,
              onTap: onSearch,
            ),
          Expanded(
            child: Center(
              child: Builder(
                builder: (ctx) => _TitleButton(
                  title: title,
                  tooltip: l.notebookMenu,
                  onTap: () => onTitleMenu(ctx),
                ),
              ),
            ),
          ),
          if (narrow)
            BarButton(
              icon: LucideIcons.search,
              tooltip: l.search,
              active: searchOpen,
              onTap: onSearch,
            ),
          ..._rightButtons(l),
        ],
      ),
    );
  }

  List<Widget> _rightButtons(AppLocalizations l) => [
    ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BarButton(
            icon: LucideIcons.undo2,
            tooltip: l.undo,
            onTap: controller.canUndo ? controller.undo : null,
          ),
          BarButton(
            icon: LucideIcons.redo2,
            tooltip: l.redo,
            onTap: controller.canRedo ? controller.redo : null,
          ),
        ],
      ),
    ),
    if (onScan != null)
      BarButton(
        icon: LucideIcons.scanLine,
        tooltip: l.scanDocument,
        onTap: onScan,
      ),
    Builder(
      builder: (ctx) => BarButton(
        icon: LucideIcons.filePlus2,
        tooltip: l.pageManagement,
        onTap: () => onPageMenu(ctx),
      ),
    ),
    Builder(
      builder: (ctx) => BarButton(
        icon: LucideIcons.share,
        tooltip: l.share,
        onTap: () => onShare(ctx),
      ),
    ),
    BarButton(
      key: moreKey,
      icon: LucideIcons.ellipsis,
      tooltip: l.moreItems,
      active: moreOpen,
      onTap: onMore,
    ),
  ];

  /// Breite Ansicht: links Bibliothek/Seiten/Suche (+ Titel, wenn Platz
  /// ist), Werkzeuge genau in der Mitte, rechts Widerrufen … Mehr.
  Widget _withTools(BuildContext context, AppLocalizations l) {
    return Container(
      height: EditorMetrics.navHeight,
      color: EditorColors.nav,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                BarButton(
                  icon: LucideIcons.house,
                  tooltip: l.library,
                  onTap: onLibrary,
                ),
                BarButton(
                  icon: LucideIcons.panelLeft,
                  tooltip: l.showPages,
                  active: sidebarOpen,
                  onTap: onToggleSidebar,
                ),
                BarButton(
                  icon: LucideIcons.search,
                  tooltip: l.search,
                  active: searchOpen,
                  onTap: onSearch,
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (ctx, c) => c.maxWidth < 90
                        ? const SizedBox.shrink()
                        : Align(
                            alignment: Alignment.centerLeft,
                            child: _TitleButton(
                              title: title,
                              tooltip: l.notebookMenu,
                              compact: true,
                              onTap: () => onTitleMenu(ctx),
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
          tools!,
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: _rightButtons(l),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TitleButton extends StatefulWidget {
  const _TitleButton({
    required this.title,
    required this.tooltip,
    required this.onTap,
    this.compact = false,
  });
  final String title;
  final String tooltip;
  final VoidCallback onTap;
  final bool compact;

  @override
  State<_TitleButton> createState() => _TitleButtonState();
}

class _TitleButtonState extends State<_TitleButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      waitDuration: kTooltipWait,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Haptics.selection();
            widget.onTap();
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: _hover ? 0.08 : 0),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: widget.compact
                          ? EditorColors.textMuted
                          : EditorColors.text,
                      fontSize: widget.compact ? 13.5 : 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  LucideIcons.chevronDown,
                  size: 16,
                  color: EditorColors.iconMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ab dieser Breite stehen die Werkzeuge mittig in der Kopfleiste.
const kToolsInNavWidth = 860.0;

/// Werkzeuge der Kopfleiste: Lasso, Stifte (eine Gruppe für Füller,
/// Kugelschreiber, Bleistift, Pinsel und Marker), Radierer, Text, Sticker,
/// Bild, Formen, Laser, Hand. Die Feineinstellung steckt in der Unterleiste.
class MainTools extends ConsumerWidget {
  const MainTools({
    super.key,
    required this.keys,
    required this.openPopover,
    required this.onItem,
  });

  /// Schlüssel je Eintrag (für die Position des Popovers).
  final Map<ToolbarItem, GlobalKey> keys;
  final EditorPopover? openPopover;
  final ValueChanged<ToolbarItem> onItem;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);
    final ink = t.tool == EditorTool.pen || t.tool == EditorTool.highlighter;
    final pinned = ref.watch(pinnedAccessoriesProvider);

    bool selected(ToolbarItem i) {
      if (i == ToolbarItem.elements) {
        return openPopover == EditorPopover.elements;
      }
      if (i == ToolbarItem.accessories) {
        return openPopover == EditorPopover.accessories;
      }
      if (i == ToolbarItem.pen) return ink;
      final tool = toolOf(i);
      return tool != null && tool == t.tool;
    }

    Color? badge(ToolbarItem i) => switch (i) {
      ToolbarItem.pen => Color(
        t.tool == EditorTool.highlighter ? t.highlighterColor : t.penColor,
      ),
      ToolbarItem.laser => Color(t.laserColor),
      _ => null,
    };

    // Ausgewählt: türkises Symbol auf hellem Grund, darunter die Farbe.
    Color tint(ToolbarItem i) => EditorColors.accentDeep;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (t.readOnly)
          _ReadOnlyChip(
            label: MediaQuery.sizeOf(context).width >= 1100 ? l.readOnly : '',
            onTap: () => n.setReadOnly(false),
          ),
        for (final i in kToolbarOrder) ...[
          if (i.required || !t.hiddenTools.contains(i.name))
            BarButton(
              key: keys[i],
              icon: toolbarItemIcon(i, t),
              glyph: i == ToolbarItem.pen
                  ? PenGlyph(
                      t.tool == EditorTool.highlighter
                          ? PenGlyphKind.marker
                          : penGlyphOf(t.penType),
                      ink: Color(
                        t.tool == EditorTool.highlighter
                            ? t.highlighterColor
                            : t.penColor,
                      ),
                    )
                  : null,
              tooltip: i == ToolbarItem.pen
                  ? l.penCategory
                  : toolbarItemLabel(l, i),
              selected: selected(i),
              selectedIconColor: tint(i),
              badge: badge(i),
              onTap: () {
                ToolHint.show(switch (i) {
                  ToolbarItem.pen when t.tool == EditorTool.highlighter =>
                    l.toolHighlighter,
                  ToolbarItem.pen => penTypeLabel(l, t.penType),
                  _ => toolbarItemLabel(l, i),
                });
                onItem(i);
              },
            ),
          // Angeheftetes Zubehör direkt neben dem Zubehör-Knopf
          if (i == ToolbarItem.accessories)
            for (final a in Accessory.values)
              if (pinned.contains(a))
                ListenableBuilder(
                  key: ValueKey('acc-${a.name}'),
                  listenable: AccessoryState.instance,
                  builder: (context, _) => BarButton(
                    icon: accessoryIcon(a),
                    tooltip: accessoryLabel(l, a),
                    selected: AccessoryState.instance.isActive(a),
                    selectedIconColor: EditorColors.accentDeep,
                    onTap: () {
                      ToolHint.show(accessoryLabel(l, a));
                      AccessoryState.instance.toggle(a);
                    },
                  ),
                ),
        ],
      ],
    );
  }
}

/// Eigene Werkzeugzeile unter der Navigation (schmale Ansicht).
class ToolRow extends StatelessWidget {
  const ToolRow({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: EditorMetrics.toolbarHeight,
      decoration: BoxDecoration(
        color: EditorColors.nav,
        border: const Border(top: BorderSide(color: EditorColors.hairline)),
      ),
      child: Center(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: child,
        ),
      ),
    );
  }
}

/// Schwebende Unterleiste unter der Kopfleiste: Arten des Werkzeugs |
/// Stärken | Farben | „+“. Ein zweites Antippen des gewählten Eintrags öffnet
/// die ausführlichen Einstellungen (Art), den Größenregler (Stärke) bzw. die
/// Farbauswahl (Farbe).
class ToolSubBar extends ConsumerStatefulWidget {
  const ToolSubBar({
    super.key,
    required this.controller,
    required this.openPopover,
    required this.onOpen,
    required this.onClose,
    required this.onColor,
    required this.currentPageId,
    required this.onPaste,
  });

  final EditorController controller;
  final EditorPopover? openPopover;

  /// Öffnet [p] am Eintrag [anchor] (bzw. schließt es, wenn [toggle] und
  /// es dort schon offen ist).
  final void Function(EditorPopover p, GlobalKey anchor, {bool toggle}) onOpen;
  final VoidCallback onClose;

  /// Farbe gewählt (für die gerade bearbeitete Textbox).
  final ValueChanged<int> onColor;
  final String? Function() currentPageId;
  final VoidCallback onPaste;

  /// Höhe der Leiste.
  static const height = 50.0;

  @override
  ConsumerState<ToolSubBar> createState() => _ToolSubBarState();
}

class _ToolSubBarState extends ConsumerState<ToolSubBar> {
  final _keys = <String, GlobalKey>{};
  GlobalKey _k(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  void _open(EditorPopover p, String id, {bool toggle = true}) =>
      widget.onOpen(p, _k(id), toggle: toggle);

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(toolSettingsProvider);
    final children = switch (t.tool) {
      EditorTool.pen || EditorTool.highlighter => _ink(t),
      EditorTool.eraser => _eraser(t),
      EditorTool.shape => _shape(t),
      EditorTool.text => _text(t),
      EditorTool.laser => _laser(t),
      EditorTool.lasso => _lasso(),
      EditorTool.hand => const <Widget>[],
    };
    final group = switch (t.tool) {
      EditorTool.highlighter => EditorTool.pen,
      final x => x,
    };
    final maxW = MediaQuery.sizeOf(context).width - 24;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, -0.15),
            end: Offset.zero,
          ).animate(a),
          child: child,
        ),
      ),
      child: children.isEmpty
          ? const SizedBox.shrink(key: ValueKey('none'))
          : ConstrainedBox(
              key: ValueKey(group),
              constraints: BoxConstraints(maxWidth: maxW),
              child: Container(
                width: _barWidth(children, maxW),
                height: ToolSubBar.height,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: EditorColors.toolbar.withValues(alpha: 0.97),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: EditorColors.hairline),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x66000000),
                      blurRadius: 18,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: _spread(children, maxW),
              ),
            ),
    );
  }

  ToolSettingsNotifier get _n => ref.read(toolSettingsProvider.notifier);

  /// Gruppen (getrennt durch [_SubSep]).
  static List<List<Widget>> _groups(List<Widget> children) {
    final groups = <List<Widget>>[[]];
    for (final c in children) {
      if (c is _SubSep) {
        groups.add([]);
      } else {
        groups.last.add(c);
      }
    }
    return groups.where((g) => g.isNotEmpty).toList();
  }

  static int _count(List<Widget> children) =>
      children.where((c) => c is! _SubSep).length;

  /// Lange Leiste: je Eintrag großzügig Platz, höchstens so breit wie die
  /// Ansicht; null = so schmal wie der Inhalt (scrollbar, z. B. iPhone).
  double? _barWidth(List<Widget> children, double maxW) {
    final n = _count(children);
    final want = (n * 66.0).clamp(440.0, 900.0);
    if (maxW < n * 50.0) return null;
    return math.min(want, maxW);
  }

  /// Einträge gleichmäßig über die lange Leiste verteilt, Gruppen durch
  /// Trennstriche getrennt.
  Widget _spread(List<Widget> children, double maxW) {
    if (_barWidth(children, maxW) == null) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(mainAxisSize: MainAxisSize.min, children: children),
      );
    }
    final groups = _groups(children);
    var n = 0;
    return Row(
      children: [
        for (var i = 0; i < groups.length; i++) ...[
          if (i > 0) const _SubSep(),
          Expanded(
            flex: groups[i].length,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [for (final c in groups[i]) _Stagger(n++, child: c)],
            ),
          ),
        ],
      ],
    );
  }

  // ------------------------------------------------------------ Bausteine

  List<Widget> _widths({
    required List<double> values,
    required int index,
    required double min,
    required double max,
    bool dots = false,
  }) => [
    for (var i = 0; i < values.length; i++)
      _SubTile(
        key: _k('w$i'),
        tooltip: '${SizeControl.format(values[i])} pt',
        selected: i == index,
        onTap: () {
          if (i == index) {
            _open(EditorPopover.size, 'w$i');
          } else {
            widget.onClose();
            _n.selectWidthIndex(i);
          }
        },
        child: _WidthGlyph(
          t: math.sqrt(((values[i] - min) / (max - min)).clamp(0.0, 1.0)),
          rank: values.where((v) => v < values[i]).length,
          dot: dots,
        ),
      ),
  ];

  List<Widget> _colors(List<int> colors, int index, {bool add = true}) {
    final l = AppLocalizations.of(context);
    return [
      for (var i = 0; i < colors.length; i++)
        Padding(
          key: _k('c$i'),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Swatch(
            color: colors[i],
            size: 28,
            selected: i == index,
            onTap: () {
              if (i == index) {
                _open(EditorPopover.color, 'c$i');
              } else {
                widget.onClose();
                _n.selectColorIndex(i);
                widget.onColor(colors[i]);
              }
            },
          ),
        ),
      if (add)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Tooltip(
            message: l.addColor,
            child: GestureDetector(
              key: _k('add'),
              onTap: () {
                Haptics.selection();
                if (colors.length < 8) {
                  _n.addColor(colors[index.clamp(0, colors.length - 1)]);
                }
                _open(EditorPopover.color, 'add', toggle: false);
              },
              child: const SizedBox(
                width: 28,
                height: 28,
                child: CustomPaint(
                  painter: _DashedCirclePainter(),
                  child: Icon(
                    LucideIcons.plus,
                    size: 15,
                    color: EditorColors.icon,
                  ),
                ),
              ),
            ),
          ),
        ),
    ];
  }

  // ------------------------------------------------------- Je Werkzeug

  List<Widget> _ink(ToolSettings t) {
    final l = AppLocalizations.of(context);
    final hl = t.tool == EditorTool.highlighter;
    return [
      for (final p in PenType.values)
        _SubTile(
          key: _k('type${p.name}'),
          tooltip: penTypeLabel(l, p),
          selected: !hl && t.penType == p,
          accent: true,
          onTap: () {
            if (!hl && t.penType == p) {
              _open(EditorPopover.pen, 'type${p.name}');
            } else {
              widget.onClose();
              _n.update((s) => s.copyWith(tool: EditorTool.pen, penType: p));
            }
          },
          child: PenGlyph(penGlyphOf(p), ink: Color(t.penColor), size: 24),
        ),
      _SubTile(
        key: _k('typeMarker'),
        tooltip: l.toolHighlighter,
        selected: hl,
        accent: true,
        onTap: () {
          if (hl) {
            _open(EditorPopover.highlighter, 'typeMarker');
          } else {
            widget.onClose();
            _n.selectTool(EditorTool.highlighter);
          }
        },
        child: PenGlyph(
          PenGlyphKind.marker,
          ink: Color(t.highlighterColor),
          size: 24,
        ),
      ),
      const _SubSep(),
      ..._widths(
        values: hl ? t.highlighterWidths : t.penWidths,
        index: hl ? t.highlighterWidthIndex : t.penWidthIndex,
        min: hl ? 2 : 0.3,
        max: hl ? 48 : 16,
      ),
      const _SubSep(),
      ..._colors(
        hl ? t.highlighterColors : t.penColors,
        hl ? t.highlighterColorIndex : t.penColorIndex,
      ),
    ];
  }

  List<Widget> _eraser(ToolSettings t) {
    final l = AppLocalizations.of(context);
    return [
      // Ein Radierer für alles: Striche (nur die berührte Stelle),
      // Textmarker und Objekte.
      _SubTile(
        key: _k('eraser'),
        tooltip: l.toolEraser,
        selected: true,
        accent: true,
        onTap: () => _open(EditorPopover.eraser, 'eraser'),
        child: const Icon(LucideIcons.eraser),
      ),
      const _SubSep(),
      ..._widths(
        values: t.eraserSizes,
        index: t.eraserSizeIndex,
        min: 2,
        max: 60,
        dots: true,
      ),
    ];
  }

  List<Widget> _shape(ToolSettings t) {
    final l = AppLocalizations.of(context);
    return [
      for (final s in ShapeTool.values)
        _SubTile(
          key: _k('shape${s.name}'),
          tooltip: shapeLabel(l, s),
          selected: t.shapeTool == s,
          accent: true,
          onTap: () {
            if (t.shapeTool == s) {
              _open(EditorPopover.shape, 'shape${s.name}');
            } else {
              widget.onClose();
              _n.update((x) => x.copyWith(shapeTool: s));
            }
          },
          child: Icon(shapeIcon(s)),
        ),
      const _SubSep(),
      ..._widths(
        values: t.shapeWidths,
        index: t.shapeWidthIndex,
        min: 0.3,
        max: 16,
      ),
      const _SubSep(),
      ..._colors(t.penColors, t.penColorIndex),
    ];
  }

  List<Widget> _text(ToolSettings t) {
    final l = AppLocalizations.of(context);
    final c = widget.controller;
    void apply(
      ToolSettings Function(ToolSettings) change, {
      double? fontSize,
      bool? bold,
      bool? italic,
      bool? underline,
    }) {
      widget.onClose();
      _n.update(change);
      if (c.editing != null) {
        c.updateEditingText(
          fontSize: fontSize,
          bold: bold,
          italic: italic,
          underline: underline,
        );
      }
    }

    return [
      _SubTile(
        key: _k('bold'),
        tooltip: l.bold,
        selected: t.textBold,
        onTap: () =>
            apply((s) => s.copyWith(textBold: !t.textBold), bold: !t.textBold),
        child: const Icon(LucideIcons.bold),
      ),
      _SubTile(
        key: _k('italic'),
        tooltip: l.italic,
        selected: t.textItalic,
        onTap: () => apply(
          (s) => s.copyWith(textItalic: !t.textItalic),
          italic: !t.textItalic,
        ),
        child: const Icon(LucideIcons.italic),
      ),
      _SubTile(
        key: _k('underline'),
        tooltip: l.underline,
        selected: t.textUnderline,
        onTap: () => apply(
          (s) => s.copyWith(textUnderline: !t.textUnderline),
          underline: !t.textUnderline,
        ),
        child: const Icon(LucideIcons.underline),
      ),
      const _SubSep(),
      for (final size in const [14.0, 18.0, 24.0, 32.0])
        _SubTile(
          key: _k('size$size'),
          tooltip: '${l.size} ${size.round()}',
          selected: t.textSize == size,
          onTap: () => apply((s) => s.copyWith(textSize: size), fontSize: size),
          child: Text(
            '${size.round()}',
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ),
      const _SubSep(),
      ..._colors(t.penColors, t.penColorIndex),
      const _SubSep(),
      _SubTile(
        key: _k('textMore'),
        tooltip: l.settings,
        selected: false,
        onTap: () => _open(EditorPopover.text, 'textMore'),
        child: const Icon(LucideIcons.slidersHorizontal),
      ),
    ];
  }

  List<Widget> _laser(ToolSettings t) {
    final l = AppLocalizations.of(context);
    return [
      for (final c in kLaserPalette)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Tooltip(
            message: l.color,
            child: Swatch(
              color: c,
              size: 28,
              selected: t.laserColor == c,
              onTap: () {
                widget.onClose();
                _n.update((s) => s.copyWith(laserColor: c));
              },
            ),
          ),
        ),
      const _SubSep(),
      ..._widths(
        values: t.laserSizes,
        index: t.laserSizeIndex,
        min: 2,
        max: 24,
        dots: true,
      ),
    ];
  }

  List<Widget> _lasso() {
    final l = AppLocalizations.of(context);
    final c = widget.controller;
    return [
      _SubTile(
        key: _k('selectAll'),
        tooltip: l.selectAll,
        selected: false,
        wide: true,
        onTap: () {
          widget.onClose();
          final id = widget.currentPageId();
          if (id != null) c.selectAll(id);
        },
        child: _IconLabel(LucideIcons.squareDashedMousePointer, l.selectAll),
      ),
      ListenableBuilder(
        listenable: c,
        builder: (context, _) => _SubTile(
          key: _k('paste'),
          tooltip: l.paste,
          selected: false,
          wide: true,
          onTap: c.hasClipboard
              ? () {
                  widget.onClose();
                  widget.onPaste();
                }
              : null,
          child: _IconLabel(LucideIcons.clipboardPaste, l.paste),
        ),
      ),
    ];
  }
}

/// Eintrag der Unterleiste.
class _SubTile extends StatefulWidget {
  const _SubTile({
    super.key,
    required this.tooltip,
    required this.selected,
    required this.onTap,
    required this.child,
    this.accent = false,
    this.wide = false,
  });

  final String tooltip;
  final bool selected;
  final VoidCallback? onTap;
  final Widget child;

  /// Ausgewählt türkis mit kleinem Pfeil (Werkzeugart) statt grau.
  final bool accent;
  final bool wide;

  @override
  State<_SubTile> createState() => _SubTileState();
}

class _SubTileState extends State<_SubTile> {
  bool _hover = false;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final sel = widget.selected;
    final bg = sel
        ? (widget.accent
              ? EditorColors.selectedLight
              : Colors.white.withValues(alpha: 0.16))
        : Colors.white.withValues(alpha: _down ? 0.14 : (_hover ? 0.07 : 0));
    final fg = !enabled
        ? EditorColors.iconMuted.withValues(alpha: 0.35)
        : (sel && widget.accent ? EditorColors.accentDeep : EditorColors.icon);
    return Tooltip(
      message: widget.tooltip,
      waitDuration: kTooltipWait,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: enabled
              ? () {
                  Haptics.selection();
                  ToolHint.show(widget.tooltip);
                  widget.onTap!();
                }
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              curve: Curves.easeOutCubic,
              constraints: BoxConstraints(minWidth: widget.wide ? 0 : 40),
              padding: EdgeInsets.symmetric(
                horizontal: widget.wide ? 12 : (sel && widget.accent ? 6 : 0),
              ),
              height: 38,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: IconTheme.merge(
                data: IconThemeData(size: 20, color: fg),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: fg),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      widget.child,
                      if (sel && widget.accent) ...[
                        const SizedBox(width: 2),
                        Icon(LucideIcons.chevronDown, size: 12, color: fg),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IconLabel extends StatelessWidget {
  const _IconLabel(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(fontSize: 13.5)),
      ],
    );
  }
}

/// Trennstrich in der Unterleiste.
class _SubSep extends StatelessWidget {
  const _SubSep();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 26,
    margin: const EdgeInsets.symmetric(horizontal: 6),
    color: EditorColors.hairline,
  );
}

/// Stärke als waagrechter Strich (Stifte, Formen) bzw. Punkt (Radierer,
/// Laser); [t] liegt zwischen 0 (fein) und 1 (dick).
class _WidthGlyph extends StatelessWidget {
  const _WidthGlyph({required this.t, required this.rank, this.dot = false});
  final double t;

  /// Rang unter den Vorgaben (0 = dünnste): hält die Stufen gut
  /// unterscheidbar, auch wenn die Werte nah beieinander liegen.
  final int rank;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final color = IconTheme.of(context).color ?? EditorColors.icon;
    if (dot) {
      final d = 6 + 3.5 * rank + 8 * t;
      return Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 1.6),
        ),
      );
    }
    final h = 1.6 + 1.6 * rank + 4 * t;
    return Container(
      width: 22,
      height: h,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(h / 2),
      ),
    );
  }
}

/// Gestrichelter Kreis um das „+“.
class _DashedCirclePainter extends CustomPainter {
  const _DashedCirclePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2 - 1;
    final c = size.center(Offset.zero);
    final paint = Paint()
      ..color = EditorColors.iconMuted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    const dashes = 14;
    const sweep = 2 * math.pi / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        i * sweep,
        sweep * 0.55,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedCirclePainter oldDelegate) => false;
}

class _ReadOnlyChip extends StatelessWidget {
  const _ReadOnlyChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Haptics.selection();
        onTap();
      },
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: EditorColors.accentSoft,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.lock, size: 14, color: EditorColors.accent),
            if (label.isNotEmpty) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  color: EditorColors.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Seitennavigation unten mittig: ‹  3 / 12  › und Lesezeichen.
class PageNavPill extends StatelessWidget {
  const PageNavPill({
    super.key,
    required this.index,
    required this.count,
    required this.bookmarked,
    required this.onPrevious,
    required this.onNext,
    required this.onOverview,
    required this.onBookmark,
  });

  final int index;
  final int count;
  final bool bookmarked;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onOverview;
  final VoidCallback onBookmark;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: EditorColors.toolbar.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: EditorColors.hairline),
        boxShadow: const [
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BarButton(
            icon: LucideIcons.chevronLeft,
            tooltip: l.previousPage,
            size: 36,
            onTap: index > 0 ? onPrevious : null,
          ),
          Tooltip(
            message: l.pageOverview,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                Haptics.selection();
                onOverview();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  child: Text(
                    '${index + 1} / $count',
                    key: ValueKey('$index/$count'),
                    style: const TextStyle(
                      color: EditorColors.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
          BarButton(
            icon: LucideIcons.chevronRight,
            tooltip: l.nextPage,
            size: 36,
            onTap: index < count - 1 ? onNext : null,
          ),
          Container(
            width: 1,
            height: 20,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            color: EditorColors.hairline,
          ),
          BarButton(
            icon: bookmarked ? LucideIcons.bookmarkCheck : LucideIcons.bookmark,
            tooltip: bookmarked ? l.removeBookmark : l.bookmarkPage,
            size: 36,
            color: bookmarked ? EditorColors.accent : null,
            onTap: onBookmark,
          ),
        ],
      ),
    );
  }
}

/// Einträge erscheinen nacheinander (kurz versetzt, leicht federnd).
class _Stagger extends StatelessWidget {
  const _Stagger(this.index, {required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final delay = 28.0 * index;
    final total = 240 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total.round()),
      curve: Interval(delay / total, 1, curve: Curves.easeOutBack),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 8),
          child: Transform.scale(scale: 0.8 + 0.2 * t, child: child),
        ),
      ),
      child: child,
    );
  }
}

/// Kurzer Hinweis mit dem Namen des gewählten Werkzeugs bzw. Stifts
/// (z. B. „Füller“), damit klar ist, was ein Symbol bedeutet.
abstract final class ToolHint {
  static final text = ValueNotifier<String?>(null);
  static Timer? _timer;

  static void show(String label) {
    if (label.isEmpty) return;
    text.value = label;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1400), () => text.value = null);
  }
}

class ToolHintBubble extends StatelessWidget {
  const ToolHintBubble({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ValueListenableBuilder<String?>(
        valueListenable: ToolHint.text,
        builder: (context, label, _) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          switchInCurve: Curves.easeOutBack,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: ScaleTransition(
              scale: Tween(begin: 0.85, end: 1.0).animate(a),
              child: child,
            ),
          ),
          child: label == null
              ? const SizedBox.shrink(key: ValueKey('none'))
              : Container(
                  key: ValueKey(label),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: EditorColors.popoverRaised.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: EditorColors.hairline),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x55000000),
                        blurRadius: 12,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: EditorColors.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
