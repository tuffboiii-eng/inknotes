import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme.dart';
import '../../../data/library_repository.dart';
import '../../../data/providers.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../library_items.dart';
import 'popover_menu.dart';

class MoveTarget {
  const MoveTarget(this.folderId);
  final String? folderId;
}

/// Ordnerauswahl zum Bewegen. Ordner, in die nicht bewegt werden darf
/// (das Objekt selbst und seine Unterordner), sind ausgegraut.
Future<MoveTarget?> showMoveSheet(BuildContext context, List<ItemRef> refs) {
  return showFormSheet<MoveTarget>(
    context,
    maxWidth: 480,
    maxHeight: 640,
    builder: (_) => _MoveSheet(refs: refs),
  );
}

class _MoveSheet extends ConsumerWidget {
  const _MoveSheet({required this.refs});
  final List<ItemRef> refs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final lib = ref.watch(libraryProvider).value;

    final rows = <Widget>[];
    if (lib != null) {
      final moving = refs.where((r) => r.isFolder).map((r) => r.id).toSet();
      rows.add(
        _FolderRow(
          icon: CupertinoIcons.square_stack_3d_up,
          name: l.topLevel,
          color: context.accent,
          depth: 0,
          enabled: true,
          onTap: () => Navigator.of(context).pop(const MoveTarget(null)),
        ),
      );

      void addChildren(String? parentId, int depth) {
        final children = lib.childFolders(
          parentId,
        )..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        for (final f in children) {
          final blocked = moving.any((m) => lib.isSelfOrDescendant(f.id, m));
          rows.add(
            _FolderRow(
              icon: CupertinoIcons.folder_fill,
              name: f.name,
              color: Color(f.color),
              depth: depth + 1,
              enabled: !blocked,
              onTap: () => Navigator.of(context).pop(MoveTarget(f.id)),
            ),
          );
          addChildren(f.id, depth + 1);
        }
      }

      addChildren(null, 0);
    }

    return Column(
      children: [
        SheetHeader(
          title: l.moveTo,
          leading: CupertinoButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
          trailing: CupertinoButton(
            onPressed: () => _newFolder(context, ref, lib),
            child: const Icon(CupertinoIcons.folder_badge_plus),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: rows,
          ),
        ),
      ],
    );
  }

  Future<void> _newFolder(
    BuildContext context,
    WidgetRef ref,
    LibrarySnapshot? lib,
  ) async {
    final l = AppLocalizations.of(context);
    final name = await showTextInputDialog(
      context,
      title: l.createFolderTitle,
      initial: l.untitledFolder,
      confirmLabel: l.create,
      cancelLabel: l.cancel,
    );
    if (name == null) return;
    await ref.read(repositoryProvider).createFolder(name);
  }
}

class _FolderRow extends StatelessWidget {
  const _FolderRow({
    required this.icon,
    required this.name,
    required this.color,
    required this.depth,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String name;
  final Color color;
  final int depth;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.35,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16.0 + depth * 22, 11, 16, 11),
          child: Row(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(fontSize: 16),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
