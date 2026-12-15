import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import 'favorites_view.dart';
import 'folder_view.dart';
import 'item_actions.dart';
import 'library_items.dart';
import 'library_scope.dart';
import 'widgets/library_grid.dart';
import 'widgets/library_header.dart';
import 'widgets/library_tile.dart';
import 'widgets/popover_menu.dart';

class TrashView extends ConsumerWidget {
  const TrashView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final scope = LibraryScope.of(context);
    final lib = ref.watch(libraryProvider).value;
    final actions = ItemActions(context, ref);
    final locale = Localizations.localeOf(context).toLanguageTag();

    final items = lib == null
        ? const <LibraryItem>[]
        : (<LibraryItem>[
            ...lib.trashedFolders.map(FolderItem.new),
            ...lib.trashedNotebooks.map(NotebookItem.new),
          ]..sort((a, b) => b.deletedAt!.compareTo(a.deletedAt!)));

    return Material(
      color: context.groupedBackground,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          ...libraryHeaderSlivers(
            context,
            title: l.trash,
            leading: sidebarToggle(scope),
            trailing: items.isEmpty
                ? null
                : CupertinoButton(
                    padding: EdgeInsets.zero,
                    onPressed: () async {
                      final ok = await showConfirmDialog(
                        context,
                        title: l.emptyTrash,
                        message: l.emptyTrashConfirm,
                        confirmLabel: l.emptyTrash,
                        cancelLabel: l.cancel,
                      );
                      if (ok) {
                        await ref.read(repositoryProvider).emptyTrash();
                        Haptics.heavy();
                      }
                    },
                    child: Text(
                      l.emptyTrash,
                      style: const TextStyle(color: AppColors.destructive),
                    ),
                  ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(
                l.trashInfo,
                style: TextStyle(color: context.secondaryLabel, fontSize: 14),
              ),
            ),
          ),
          if (items.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: CupertinoIcons.trash,
                title: l.trashEmpty,
              ),
            )
          else
            LibraryGrid(
              itemCount: items.length,
              itemBuilder: (context, i) {
                final item = items[i];
                return Builder(
                  builder: (tileContext) {
                    return LibraryTile(
                      key: ValueKey(item.ref),
                      item: item,
                      subtitle: formatItemDate(item.deletedAt!, l, locale),
                      onTap: () =>
                          actions.showTrashMenu(item, anchor: tileContext),
                      onMenu: (anchor, _) =>
                          actions.showTrashMenu(item, anchor: anchor),
                    );
                  },
                );
              },
            ),
          const SliverToBoxAdapter(child: SizedBox(height: 80)),
        ],
      ),
    );
  }
}
