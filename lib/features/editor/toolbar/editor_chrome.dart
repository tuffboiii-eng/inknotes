import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../editor_controller.dart';
import '../tool_settings.dart';
import 'color_picker.dart';
import 'editor_theme.dart';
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
    required this.onShare,
    required this.onMore,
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
  final void Function(BuildContext anchor) onShare;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final narrow = MediaQuery.sizeOf(context).width < 600;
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
  });
  final String title;
  final String tooltip;
  final VoidCallback onTap;

  @override
  State<_TitleButton> createState() => _TitleButtonState();
}

class _TitleButtonState extends State<_TitleButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 600),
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
                    style: const TextStyle(
                      color: EditorColors.text,
                      fontSize: 15,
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

/// Werkzeugleiste (anthrazit): Stift, Textmarker, Radierer, Lasso, Formen,
/// Bild, Text, Sticker, Laser, Hand – rechts Schnellfarben und -stärken.
class EditorToolBar extends ConsumerWidget {
  const EditorToolBar({
    super.key,
    required this.keys,
    required this.openPopover,
    required this.onItem,
    required this.onQuickColor,
  });

  /// Schlüssel je Eintrag (für die Position des Popovers).
  final Map<ToolbarItem, GlobalKey> keys;
  final EditorPopover? openPopover;
  final ValueChanged<ToolbarItem> onItem;

  /// Schnellfarbe gewählt (für die gerade bearbeitete Textbox).
  final ValueChanged<int> onQuickColor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);
    final width = MediaQuery.sizeOf(context).width;

    bool selected(ToolbarItem i) {
      if (i == ToolbarItem.elements) {
        return openPopover == EditorPopover.elements;
      }
      final tool = toolOf(i);
      return tool != null && tool == t.tool;
    }

    Color? badge(ToolbarItem i) => switch (i) {
      ToolbarItem.pen => Color(t.penColor),
      ToolbarItem.highlighter => Color(t.highlighterColor),
      ToolbarItem.laser => Color(t.laserColor),
      _ => null,
    };

    final items = [
      for (final i in ToolbarItem.values)
        if (i.required || !t.hiddenTools.contains(i.name)) i,
    ];

    // Schnellzugriff rechts: Farben und Stärken des aktuellen Werkzeugs.
    final quick = <Widget>[];
    final showQuick = width >= 820;
    // Breit (iPad quer): Farben + Stärken; schmaler: nur Farben.
    final wide = width >= 1100;
    final sideW = wide ? 200.0 : (showQuick ? 104.0 : 0.0);
    if (showQuick) {
      final isHl = t.tool == EditorTool.highlighter;
      if (t.tool.usesPenColors || isHl) {
        final colors = isHl ? t.highlighterColors : t.penColors;
        final ci = isHl ? t.highlighterColorIndex : t.penColorIndex;
        for (var i = 0; i < colors.length && i < (wide ? 4 : 3); i++) {
          quick.add(
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Swatch(
                color: colors[i],
                size: 24,
                selected: i == ci,
                onTap: () {
                  n.selectColorIndex(i);
                  onQuickColor(colors[i]);
                },
              ),
            ),
          );
        }
      }
      if (wide &&
          (t.tool == EditorTool.pen ||
              t.tool == EditorTool.highlighter ||
              t.tool == EditorTool.shape)) {
        final isShape = t.tool == EditorTool.shape;
        final widths = isHl
            ? t.highlighterWidths
            : (isShape ? t.shapeWidths : t.penWidths);
        final wi = isHl
            ? t.highlighterWidthIndex
            : (isShape ? t.shapeWidthIndex : t.penWidthIndex);
        final min = isHl ? 2.0 : 0.3, max = isHl ? 48.0 : 16.0;
        quick.add(const SizedBox(width: 8));
        for (var i = 0; i < widths.length; i++) {
          // gleiche (quadratische) Skala wie der Regler im Popover
          final f = math.sqrt(
            ((widths[i] - min) / (max - min)).clamp(0.0, 1.0),
          );
          final d = 3 + f * 12;
          quick.add(
            GestureDetector(
              onTap: () {
                Haptics.selection();
                n.selectWidthIndex(i);
              },
              child: Container(
                width: 30,
                height: 30,
                margin: const EdgeInsets.symmetric(horizontal: 1),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == wi
                      ? Colors.white.withValues(alpha: 0.14)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Container(
                  width: d,
                  height: d,
                  decoration: const BoxDecoration(
                    color: EditorColors.icon,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
          );
        }
      }
    }

    return Container(
      height: EditorMetrics.toolbarHeight,
      decoration: const BoxDecoration(
        color: EditorColors.toolbar,
        border: Border(bottom: BorderSide(color: EditorColors.hairline)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          // Linke Seite: Hinweis „Nur lesen“ (antippen beendet ihn).
          SizedBox(
            width: wide ? sideW : 0,
            child: Align(
              alignment: Alignment.centerLeft,
              child: t.readOnly && wide
                  ? _ReadOnlyChip(
                      label: l.readOnly,
                      onTap: () => n.setReadOnly(false),
                    )
                  : null,
            ),
          ),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (t.readOnly && !wide)
                      _ReadOnlyChip(
                        label: '',
                        onTap: () => n.setReadOnly(false),
                      ),
                    for (final i in items)
                      BarButton(
                        key: keys[i],
                        icon: toolbarItemIcon(i, t),
                        tooltip: toolbarItemLabel(l, i),
                        selected: selected(i),
                        badge: badge(i),
                        onTap: () => onItem(i),
                      ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(
            width: sideW,
            child: Align(
              alignment: Alignment.centerRight,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: true,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  child: Row(
                    key: ValueKey('${t.tool}'),
                    mainAxisSize: MainAxisSize.min,
                    children: quick,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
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
            const Icon(LucideIcons.lock, size: 14, color: EditorColors.accent),
            if (label.isNotEmpty) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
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
