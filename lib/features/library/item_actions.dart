import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/haptics.dart';
import '../../data/library_repository.dart';
import '../../data/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import 'library_items.dart';
import 'widgets/cover_picker_sheet.dart';
import 'widgets/move_sheet.dart';
import 'widgets/popover_menu.dart';

/// Gemeinsame Aktionen für Ordner und Notizbücher.
class ItemActions {
  ItemActions(this.context, this.ref);

  final BuildContext context;
  final WidgetRef ref;

  LibraryRepository get _repo => ref.read(repositoryProvider);
  AppLocalizations get _l10n => AppLocalizations.of(context);

  Future<void> showMenu(
    LibraryItem item, {
    BuildContext? anchor,
    Offset? position,
    VoidCallback? onOpen,
  }) {
    final l = _l10n;
    final actions = <MenuAction>[
      if (onOpen != null)
        MenuAction(
          label: l.open,
          icon: CupertinoIcons.book,
          onSelected: onOpen,
        ),
      MenuAction(
        label: l.rename,
        icon: CupertinoIcons.pencil,
        onSelected: () => rename(item),
      ),
      MenuAction(
        label: item.isFavorite ? l.removeFavorite : l.addFavorite,
        icon: item.isFavorite ? CupertinoIcons.star_slash : CupertinoIcons.star,
        onSelected: () => toggleFavorite(item),
      ),
      MenuAction(
        label: l.moveTo,
        icon: CupertinoIcons.folder,
        onSelected: () => move([item.ref]),
      ),
      if (item is NotebookItem) ...[
        MenuAction(
          label: l.duplicate,
          icon: CupertinoIcons.plus_square_on_square,
          onSelected: () => duplicate([item.ref]),
        ),
        MenuAction(
          label: l.changeCover,
          icon: CupertinoIcons.paintbrush,
          onSelected: () => changeCover(item),
        ),
      ],
      if (item is FolderItem)
        MenuAction(
          label: l.changeColor,
          icon: CupertinoIcons.paintbrush,
          onSelected: () => changeFolderColor(item),
        ),
      MenuAction(
        label: l.moveToTrash,
        icon: CupertinoIcons.trash,
        destructive: true,
        dividerBefore: true,
        onSelected: () => trash([item.ref]),
      ),
    ];
    return showPopoverMenu(
      anchor ?? context,
      actions,
      globalPosition: position,
    );
  }

  Future<void> rename(LibraryItem item) async {
    final l = _l10n;
    final name = await showTextInputDialog(
      context,
      title: l.rename,
      initial: item.title,
      confirmLabel: l.save,
      cancelLabel: l.cancel,
    );
    if (name == null) return;
    switch (item) {
      case FolderItem():
        await _repo.renameFolder(item.id, name);
      case NotebookItem():
        await _repo.renameNotebook(item.id, name);
    }
  }

  Future<void> toggleFavorite(LibraryItem item) async {
    Haptics.light();
    switch (item) {
      case FolderItem():
        await _repo.setFolderFavorite(item.id, !item.isFavorite);
      case NotebookItem():
        await _repo.setNotebookFavorite(item.id, !item.isFavorite);
    }
  }

  Future<void> setFavorite(List<ItemRef> refs, bool favorite) async {
    for (final r in refs) {
      r.isFolder
          ? await _repo.setFolderFavorite(r.id, favorite)
          : await _repo.setNotebookFavorite(r.id, favorite);
    }
  }

  Future<void> move(List<ItemRef> refs) async {
    final target = await showMoveSheet(context, refs);
    if (target == null) return;
    await moveTo(refs, target.folderId);
  }

  /// Bewegt Objekte in [folderId] (null = oberste Ebene). Ungültige Ziele
  /// (Ordner in sich selbst) werden übersprungen.
  Future<void> moveTo(List<ItemRef> refs, String? folderId) async {
    final lib = ref.read(libraryProvider).value;
    if (lib == null) return;
    var moved = 0;
    for (final r in refs) {
      if (r.isFolder) {
        if (folderId != null && lib.isSelfOrDescendant(folderId, r.id)) {
          continue;
        }
        if (lib.folder(r.id)?.parentId == folderId) continue;
        await _repo.moveFolder(r.id, folderId);
      } else {
        await _repo.moveNotebook(r.id, folderId);
      }
      moved++;
    }
    if (moved == 0 || !context.mounted) return;
    Haptics.medium();
    final name = lib.folder(folderId)?.name ?? _l10n.documents;
    showToast(context, _l10n.movedTo(name));
  }

  Future<void> duplicate(List<ItemRef> refs) async {
    for (final r in refs.where((r) => !r.isFolder)) {
      await _repo.duplicateNotebook(r.id, titleSuffix: _l10n.copySuffix);
    }
    Haptics.light();
  }

  Future<void> trash(List<ItemRef> refs) async {
    for (final r in refs) {
      r.isFolder
          ? await _repo.trashFolder(r.id)
          : await _repo.trashNotebook(r.id);
    }
    Haptics.medium();
    if (!context.mounted) return;
    final repo = _repo;
    showToast(
      context,
      _l10n.movedToTrash,
      actionLabel: _l10n.undo,
      onAction: () async {
        for (final r in refs) {
          r.isFolder
              ? await repo.restoreFolder(r.id)
              : await repo.restoreNotebook(r.id);
        }
      },
    );
  }

  Future<void> changeCover(NotebookItem item) async {
    final result = await showCoverPicker(
      context,
      pattern: item.notebook.coverPattern,
      color: item.notebook.coverColor,
    );
    if (result == null) return;
    await _repo.setNotebookCover(item.id, result.pattern, result.color);
  }

  Future<void> changeFolderColor(FolderItem item) async {
    final color = await showColorPicker(context, item.folder.color);
    if (color == null) return;
    await _repo.setFolderColor(item.id, color);
  }

  // ------------------------------------------------------------ Papierkorb

  Future<void> showTrashMenu(LibraryItem item, {BuildContext? anchor}) {
    final l = _l10n;
    return showPopoverMenu(anchor ?? context, [
      MenuAction(
        label: l.restore,
        icon: CupertinoIcons.arrow_uturn_left,
        onSelected: () => restore([item.ref]),
      ),
      MenuAction(
        label: l.deletePermanently,
        icon: CupertinoIcons.trash,
        destructive: true,
        onSelected: () => deletePermanently(item),
      ),
    ]);
  }

  Future<void> restore(List<ItemRef> refs) async {
    for (final r in refs) {
      r.isFolder
          ? await _repo.restoreFolder(r.id)
          : await _repo.restoreNotebook(r.id);
    }
    Haptics.light();
  }

  Future<void> deletePermanently(LibraryItem item) async {
    final l = _l10n;
    final ok = await showConfirmDialog(
      context,
      title: l.deletePermanently,
      message: l.deleteConfirm(item.title),
      confirmLabel: l.deletePermanently,
      cancelLabel: l.cancel,
    );
    if (!ok) return;
    item is FolderItem
        ? await _repo.deleteFolderPermanently(item.id)
        : await _repo.deleteNotebookPermanently(item.id);
    Haptics.heavy();
  }
}
