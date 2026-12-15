import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics.dart';
import '../../core/settings.dart';
import '../../core/theme.dart';
import '../../data/library_repository.dart';
import '../../data/providers.dart';
import '../pdf/pdf_import.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../models/enums.dart';
import 'item_actions.dart';
import 'library_items.dart';
import 'library_scope.dart';
import 'widgets/library_grid.dart';
import 'widgets/library_header.dart';
import 'widgets/library_tile.dart';
import 'widgets/new_notebook_sheet.dart';
import 'widgets/popover_menu.dart';

/// Inhalt eines Ordners (bzw. der obersten Ebene, wenn [folderId] null ist).
class FolderView extends ConsumerStatefulWidget {
  const FolderView({super.key, this.folderId});
  final String? folderId;

  @override
  ConsumerState<FolderView> createState() => _FolderViewState();
}

class _FolderViewState extends ConsumerState<FolderView> {
  final _search = TextEditingController();
  String _query = '';
  bool _selecting = false;
  final Set<ItemRef> _selected = {};
  bool _popScheduled = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  ItemActions get _actions => ItemActions(context, ref);

  void _toggleSelecting() {
    Haptics.selection();
    setState(() {
      _selecting = !_selecting;
      _selected.clear();
    });
  }

  void _openItem(LibraryItem item) {
    if (_selecting) {
      Haptics.selection();
      setState(() {
        _selected.contains(item.ref)
            ? _selected.remove(item.ref)
            : _selected.add(item.ref);
      });
      return;
    }
    switch (item) {
      case FolderItem(:final folder):
        Haptics.light();
        Navigator.of(context).push(
          CupertinoPageRoute(
            title: folder.name,
            builder: (_) => FolderView(folderId: folder.id),
          ),
        );
      case NotebookItem(:final notebook):
        LibraryScope.of(context).openNotebook(context, notebook.id);
    }
  }

  Future<void> _showNewMenu(BuildContext anchor) {
    final l = AppLocalizations.of(context);
    return showPopoverMenu(anchor, [
      MenuAction(
        label: l.newNotebook,
        icon: CupertinoIcons.book,
        onSelected: _newNotebook,
      ),
      MenuAction(
        label: l.newFolder,
        icon: CupertinoIcons.folder_badge_plus,
        onSelected: _newFolder,
      ),
      MenuAction(
        label: l.importPdf,
        icon: CupertinoIcons.doc_text,
        onSelected: _importPdf,
      ),
    ]);
  }

  Future<void> _newNotebook() async {
    final id = await showNewNotebookSheet(context, folderId: widget.folderId);
    if (id != null && mounted) {
      LibraryScope.of(context).openNotebook(context, id);
    }
  }

  Future<void> _importPdf() async {
    final id = await importPdfAsNotebook(
      context,
      ref,
      folderId: widget.folderId,
    );
    if (id != null && mounted) {
      LibraryScope.of(context).openNotebook(context, id);
    }
  }

  Future<void> _newFolder() async {
    final l = AppLocalizations.of(context);
    final name = await showTextInputDialog(
      context,
      title: l.createFolderTitle,
      initial: l.untitledFolder,
      confirmLabel: l.create,
      cancelLabel: l.cancel,
    );
    if (name == null) return;
    Haptics.light();
    await ref
        .read(repositoryProvider)
        .createFolder(name, parentId: widget.folderId);
  }

  Future<void> _showSortMenu(BuildContext anchor) {
    final l = AppLocalizations.of(context);
    final settings = ref.read(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    MenuAction entry(SortMode mode, String label) => MenuAction(
      label: label,
      icon: settings.sortMode == mode
          ? (settings.sortAscending
                ? CupertinoIcons.chevron_up
                : CupertinoIcons.chevron_down)
          : CupertinoIcons.line_horizontal_3_decrease,
      checked: settings.sortMode == mode,
      onSelected: () => notifier.setSort(mode),
    );
    return showPopoverMenu(anchor, [
      entry(SortMode.modified, l.sortModified),
      entry(SortMode.created, l.sortCreated),
      entry(SortMode.title, l.sortTitle),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scope = LibraryScope.of(context);
    final settings = ref.watch(settingsProvider);
    final libAsync = ref.watch(libraryProvider);
    final lib = libAsync.value;

    // Ordner wurde gelöscht oder in den Papierkorb gelegt → zurück.
    if (lib != null &&
        widget.folderId != null &&
        (lib.folder(widget.folderId) == null ||
            lib.isFolderHidden(widget.folderId)) &&
        !_popScheduled) {
      _popScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }

    final folder = lib?.folder(widget.folderId);
    final title = folder?.name ?? l.documents;
    final isRoot = widget.folderId == null;

    final searching = _query.trim().isNotEmpty;
    final items = lib == null
        ? const <LibraryItem>[]
        : searching
        ? _searchResults(lib, settings)
        : sortItems(
            lib.childFolders(widget.folderId),
            lib.notebooksIn(widget.folderId),
            settings,
          );

    Widget? leading;
    if (isRoot && scope.isWide && !scope.sidebarVisible) {
      leading = CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: scope.toggleSidebar,
        child: const Icon(CupertinoIcons.sidebar_left),
      );
    } else if (isRoot && !scope.isWide) {
      leading = CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: scope.openSettings,
        child: const Icon(CupertinoIcons.gear),
      );
    }

    return Material(
      color: context.groupedBackground,
      child: Stack(
        children: [
          CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              ...libraryHeaderSlivers(
                context,
                title: title,
                leading: leading,
                trailing: _selecting
                    ? CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: _toggleSelecting,
                        child: Text(
                          l.done,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Builder(
                            builder: (anchor) => CupertinoButton(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              onPressed: () => _showSortMenu(anchor),
                              child: const Icon(
                                CupertinoIcons.arrow_up_arrow_down,
                              ),
                            ),
                          ),
                          CupertinoButton(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            onPressed: _toggleSelecting,
                            child: Text(l.select),
                          ),
                          Builder(
                            builder: (anchor) => CupertinoButton(
                              padding: const EdgeInsets.only(left: 8),
                              onPressed: () => _showNewMenu(anchor),
                              child: const Icon(CupertinoIcons.add),
                            ),
                          ),
                        ],
                      ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: CupertinoSearchTextField(
                    controller: _search,
                    placeholder: l.searchHint,
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
              ),
              if (lib == null)
                const SliverFillRemaining(
                  child: Center(child: CupertinoActivityIndicator()),
                )
              else if (items.isEmpty && searching)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: CupertinoIcons.search,
                    title: l.noResults,
                  ),
                )
              else
                LibraryGrid(
                  leading: searching || _selecting
                      ? null
                      : NewItemTile(label: l.newItem, onTap: _showNewMenu),
                  itemCount: items.length,
                  itemBuilder: (context, i) {
                    final item = items[i];
                    final selected = _selected.contains(item.ref);
                    return LibraryTile(
                      key: ValueKey(item.ref),
                      item: item,
                      selectionMode: _selecting,
                      selected: selected,
                      subtitle: searching ? _pathLabel(lib, item, l) : null,
                      dragPayload: _selecting && selected
                          ? _selected.toList()
                          : [item.ref],
                      onDropInto: item is FolderItem
                          ? (refs) => _actions.moveTo(refs, item.id)
                          : null,
                      onTap: () => _openItem(item),
                      onMenu: (anchor, pos) => _actions.showMenu(
                        item,
                        anchor: anchor,
                        position: pos,
                      ),
                    );
                  },
                ),
              if (lib != null && items.isEmpty && !searching)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: EmptyState(
                      icon: CupertinoIcons.book,
                      title: l.emptyFolder,
                      message: l.emptyFolderHint,
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
            ],
          ),
          _SelectionBar(
            visible: _selecting,
            count: _selected.length,
            onFavorite: () => _actions.setFavorite(_selected.toList(), true),
            onMove: () async {
              await _actions.move(_selected.toList());
              if (mounted) setState(_selected.clear);
            },
            onDuplicate: () => _actions.duplicate(_selected.toList()),
            onTrash: () async {
              await _actions.trash(_selected.toList());
              if (mounted) setState(_selected.clear);
            },
          ),
        ],
      ),
    );
  }

  List<LibraryItem> _searchResults(LibrarySnapshot lib, AppSettings settings) {
    final q = _query.trim().toLowerCase();
    return sortItems(
      lib.folders.where(
        (f) =>
            f.deletedAt == null &&
            lib.isFolderLive(f) &&
            f.name.toLowerCase().contains(q),
      ),
      lib.notebooks.where(
        (n) => lib.isNotebookLive(n) && n.title.toLowerCase().contains(q),
      ),
      settings,
    );
  }

  String _pathLabel(LibrarySnapshot lib, LibraryItem item, AppLocalizations l) {
    final parentId = switch (item) {
      FolderItem(:final folder) => folder.parentId,
      NotebookItem(:final notebook) => notebook.folderId,
    };
    return lib.folder(parentId)?.name ?? l.documents;
  }
}

class _SelectionBar extends StatelessWidget {
  const _SelectionBar({
    required this.visible,
    required this.count,
    required this.onFavorite,
    required this.onMove,
    required this.onDuplicate,
    required this.onTrash,
  });

  final bool visible;
  final int count;
  final VoidCallback onFavorite;
  final VoidCallback onMove;
  final VoidCallback onDuplicate;
  final VoidCallback onTrash;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final enabled = count > 0;
    Widget button(IconData icon, VoidCallback onTap, {Color? color}) =>
        CupertinoButton(
          onPressed: enabled ? onTap : null,
          child: Icon(icon, color: enabled ? color : null),
        );

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      left: 0,
      right: 0,
      bottom: visible ? 0 : -120,
      child: ClipRect(
        child: Container(
          decoration: BoxDecoration(
            color: context.surface.withValues(alpha: 0.96),
            border: Border(
              top: BorderSide(color: context.separator, width: 0.5),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 56,
              child: Row(
                children: [
                  button(CupertinoIcons.star, onFavorite),
                  button(CupertinoIcons.folder, onMove),
                  button(CupertinoIcons.plus_square_on_square, onDuplicate),
                  Expanded(
                    child: Text(
                      l.selectedCount(count),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.secondaryLabel),
                    ),
                  ),
                  button(
                    CupertinoIcons.trash,
                    onTrash,
                    color: AppColors.destructive,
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

/// Leerer Zustand mit Symbol und Hinweis.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
  });
  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 48,
            color: context.secondaryLabel.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: context.label,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: context.secondaryLabel),
            ),
          ],
        ],
      ),
    );
  }
}
