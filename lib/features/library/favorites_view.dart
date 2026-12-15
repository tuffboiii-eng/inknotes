import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import 'folder_view.dart';
import 'item_actions.dart';
import 'library_items.dart';
import 'library_scope.dart';
import 'widgets/library_grid.dart';
import 'widgets/library_header.dart';
import 'widgets/library_tile.dart';

class FavoritesView extends ConsumerWidget {
  const FavoritesView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final scope = LibraryScope.of(context);
    final lib = ref.watch(libraryProvider).value;
    final settings = ref.watch(settingsProvider);
    final actions = ItemActions(context, ref);

    final items = lib == null
        ? const <LibraryItem>[]
        : sortItems(
            lib.folders.where(
              (f) => f.isFavorite && f.deletedAt == null && lib.isFolderLive(f),
            ),
            lib.notebooks.where((n) => n.isFavorite && lib.isNotebookLive(n)),
            settings,
          );

    return Material(
      color: context.groupedBackground,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          ...libraryHeaderSlivers(
            context,
            title: l.favorites,
            leading: sidebarToggle(scope),
          ),
          if (items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: CupertinoIcons.star,
                title: l.noFavorites,
                message: l.noFavoritesHint,
              ),
            )
          else
            LibraryGrid(
              itemCount: items.length,
              itemBuilder: (context, i) {
                final item = items[i];
                return LibraryTile(
                  key: ValueKey(item.ref),
                  item: item,
                  dragPayload: [item.ref],
                  onDropInto: item is FolderItem
                      ? (refs) => actions.moveTo(refs, item.id)
                      : null,
                  onTap: () => switch (item) {
                    FolderItem(:final folder) => scope.openFolder(folder.id),
                    NotebookItem(:final notebook) => scope.openNotebook(
                      context,
                      notebook.id,
                    ),
                  },
                  onMenu: (anchor, pos) =>
                      actions.showMenu(item, anchor: anchor, position: pos),
                );
              },
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }
}

/// Schaltfläche zum Einblenden der Seitenleiste (nur iPad, wenn ausgeblendet).
Widget? sidebarToggle(LibraryScope scope) {
  if (!scope.isWide || scope.sidebarVisible) return null;
  return CupertinoButton(
    padding: EdgeInsets.zero,
    onPressed: scope.toggleSidebar,
    child: const Icon(CupertinoIcons.sidebar_left),
  );
}
