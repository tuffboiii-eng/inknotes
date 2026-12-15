import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../editor/editor_screen.dart';
import '../editor/open_tabs.dart';
import '../settings/settings_sheet.dart';
import 'favorites_view.dart';
import 'folder_view.dart';
import 'item_actions.dart';
import 'library_items.dart';
import 'library_scope.dart';
import 'trash_view.dart';

/// Hauptbildschirm: Seitenleiste (iPad) bzw. Tab-Leiste (iPhone / schmale
/// Split-View) plus Inhaltsbereich.
class LibraryShell extends ConsumerStatefulWidget {
  const LibraryShell({super.key});

  @override
  ConsumerState<LibraryShell> createState() => _LibraryShellState();
}

class _LibraryShellState extends ConsumerState<LibraryShell> {
  final _docsNavigator = GlobalKey<NavigatorState>();
  LibrarySection _section = LibrarySection.documents;
  bool _sidebarVisible = true;

  void _showSection(LibrarySection section) {
    if (section == _section) {
      // Erneutes Tippen auf „Dokumente“ springt zur obersten Ebene.
      if (section == LibrarySection.documents) {
        _docsNavigator.currentState?.popUntil((r) => r.isFirst);
      }
      return;
    }
    Haptics.selection();
    setState(() => _section = section);
  }

  void _openFolder(String? folderId) {
    final lib = ref.read(libraryProvider).value;
    setState(() => _section = LibrarySection.documents);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final nav = _docsNavigator.currentState;
      if (nav == null || lib == null) return;
      nav.popUntil((r) => r.isFirst);
      for (final f in lib.pathTo(folderId)) {
        nav.push(
          CupertinoPageRoute(
            title: f.name,
            builder: (_) => FolderView(folderId: f.id),
          ),
        );
      }
    });
  }

  void _openNotebook(BuildContext context, String notebookId) {
    Haptics.light();
    ref.read(openTabsProvider.notifier).open(notebookId);
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 340),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => const EditorScreen(),
        transitionsBuilder: (_, anim, _, child) {
          final curved = CurvedAnimation(
            parent: anim,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween(begin: 0.92, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  void _toggleSidebar() {
    Haptics.light();
    setState(() => _sidebarVisible = !_sidebarVisible);
  }

  void _openSettings() => showSettingsSheet(context);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        final content = IndexedStack(
          index: _section.index,
          children: [
            HeroControllerScope.none(
              child: Navigator(
                key: _docsNavigator,
                onGenerateRoute: (_) => CupertinoPageRoute(
                  title: AppLocalizations.of(context).documents,
                  builder: (_) => const FolderView(),
                ),
              ),
            ),
            const FavoritesView(),
            const TrashView(),
          ],
        );

        return LibraryScope(
          openFolder: _openFolder,
          openNotebook: _openNotebook,
          showSection: _showSection,
          toggleSidebar: _toggleSidebar,
          openSettings: _openSettings,
          isWide: wide,
          sidebarVisible: _sidebarVisible,
          child: Scaffold(
            backgroundColor: context.groupedBackground,
            body: wide
                ? Row(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        width: _sidebarVisible ? 290 : 0,
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.centerRight,
                            minWidth: 290,
                            maxWidth: 290,
                            child: _Sidebar(
                              section: _section,
                              onSection: _showSection,
                              onFolder: _openFolder,
                              onHide: _toggleSidebar,
                              onSettings: _openSettings,
                            ),
                          ),
                        ),
                      ),
                      if (_sidebarVisible)
                        VerticalDivider(
                          width: 0.5,
                          thickness: 0.5,
                          color: context.separator,
                        ),
                      Expanded(child: content),
                    ],
                  )
                : content,
            bottomNavigationBar: wide
                ? null
                : CupertinoTabBar(
                    currentIndex: _section.index,
                    onTap: (i) => _showSection(LibrarySection.values[i]),
                    backgroundColor: context.surface.withValues(alpha: 0.94),
                    activeColor: context.accent,
                    items: [
                      BottomNavigationBarItem(
                        icon: const Icon(CupertinoIcons.doc_on_doc),
                        label: AppLocalizations.of(context).documents,
                      ),
                      BottomNavigationBarItem(
                        icon: const Icon(CupertinoIcons.star),
                        label: AppLocalizations.of(context).favorites,
                      ),
                      BottomNavigationBarItem(
                        icon: const Icon(CupertinoIcons.trash),
                        label: AppLocalizations.of(context).trash,
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({
    required this.section,
    required this.onSection,
    required this.onFolder,
    required this.onHide,
    required this.onSettings,
  });

  final LibrarySection section;
  final ValueChanged<LibrarySection> onSection;
  final ValueChanged<String?> onFolder;
  final VoidCallback onHide;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final lib = ref.watch(libraryProvider).value;
    final actions = ItemActions(context, ref);
    final folders = lib == null
        ? const []
        : (lib.childFolders(null)..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          ));
    final trashCount = lib == null
        ? 0
        : lib.trashedFolders.length + lib.trashedNotebooks.length;

    return ColoredBox(
      color: context.sidebarBackground,
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 8, 12),
              child: Row(
                children: [
                  Icon(
                    CupertinoIcons.pencil_outline,
                    color: context.accent,
                    size: 26,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l.appTitle,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: context.label,
                      ),
                    ),
                  ),
                  CupertinoButton(
                    padding: const EdgeInsets.all(8),
                    onPressed: onHide,
                    child: const Icon(CupertinoIcons.sidebar_left),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: [
                  _SidebarItem(
                    icon: CupertinoIcons.doc_on_doc,
                    label: l.documents,
                    selected: section == LibrarySection.documents,
                    onTap: () => onSection(LibrarySection.documents),
                    onDrop: (refs) => actions.moveTo(refs, null),
                  ),
                  _SidebarItem(
                    icon: CupertinoIcons.star,
                    label: l.favorites,
                    selected: section == LibrarySection.favorites,
                    onTap: () => onSection(LibrarySection.favorites),
                    onDrop: (refs) => actions.setFavorite(refs, true),
                  ),
                  _SidebarItem(
                    icon: CupertinoIcons.trash,
                    label: l.trash,
                    badge: trashCount > 0 ? '$trashCount' : null,
                    selected: section == LibrarySection.trash,
                    onTap: () => onSection(LibrarySection.trash),
                    onDrop: actions.trash,
                  ),
                  if (folders.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 22, 12, 6),
                      child: Text(
                        l.folders.toUpperCase(),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                          color: context.secondaryLabel,
                        ),
                      ),
                    ),
                  for (final f in folders)
                    _SidebarItem(
                      icon: CupertinoIcons.folder_fill,
                      iconColor: Color(f.color),
                      label: f.name,
                      selected: false,
                      onTap: () => onFolder(f.id),
                      onDrop: (refs) => actions.moveTo(refs, f.id),
                      canAccept: (refs) => !refs.any(
                        (r) =>
                            r.isFolder && lib!.isSelfOrDescendant(f.id, r.id),
                      ),
                    ),
                ],
              ),
            ),
            Divider(height: 0.5, thickness: 0.5, color: context.separator),
            Padding(
              padding: const EdgeInsets.all(10),
              child: _SidebarItem(
                icon: CupertinoIcons.gear,
                label: l.settings,
                selected: false,
                onTap: onSettings,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.onDrop,
    this.canAccept,
    this.iconColor,
    this.badge,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final void Function(List<ItemRef> refs)? onDrop;
  final bool Function(List<ItemRef> refs)? canAccept;
  final Color? iconColor;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    Widget row(bool hovering) {
      final bg = selected
          ? context.accent
          : hovering
          ? context.accent.withValues(alpha: 0.18)
          : Colors.transparent;
      final fg = selected ? Colors.white : context.label;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.symmetric(vertical: 1),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 21,
              color: selected ? Colors.white : (iconColor ?? context.accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, color: fg),
              ),
            ),
            if (badge != null)
              Text(
                badge!,
                style: TextStyle(
                  fontSize: 14,
                  color: selected ? Colors.white70 : context.secondaryLabel,
                ),
              ),
          ],
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: onDrop == null
          ? row(false)
          : DragTarget<List<ItemRef>>(
              onWillAcceptWithDetails: (d) {
                final ok = canAccept?.call(d.data) ?? true;
                if (ok) Haptics.selection();
                return ok;
              },
              onAcceptWithDetails: (d) => onDrop!(d.data),
              builder: (context, candidate, _) => row(candidate.isNotEmpty),
            ),
    );
  }
}
