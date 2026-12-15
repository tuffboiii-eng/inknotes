import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../../data/library_repository.dart';
import '../../../data/providers.dart';
import '../open_tabs.dart';
import 'editor_theme.dart';

const kTabBarHeight = 38.0;

/// Farben der Editor-Leisten: Tab-Leiste dunkler, aktiver Tab in der Farbe
/// der Navigationsleiste darunter.
extension EditorChrome on BuildContext {
  Color get chromeNavy => EditorColors.tabStrip;
  Color get chromeBlue => EditorColors.nav;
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
                  LucideIcons.plus,
                  size: 19,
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
                                    LucideIcons.chevronDown,
                                    size: 13,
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
                        child: Icon(LucideIcons.x, size: 14, color: fg),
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
