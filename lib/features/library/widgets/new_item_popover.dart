import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../editor/toolbar/panels.dart';

/// Blaue "+ Neu"-Pille in der Bibliotheksleiste.
class NewPillButton extends StatefulWidget {
  const NewPillButton({super.key, required this.onPressed});
  final void Function(BuildContext anchor) onPressed;

  @override
  State<NewPillButton> createState() => _NewPillButtonState();
}

class _NewPillButtonState extends State<NewPillButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: () => widget.onPressed(context),
      child: AnimatedScale(
        duration: const Duration(milliseconds: 120),
        scale: _down ? 0.94 : 1,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: context.accent,
            borderRadius: BorderRadius.circular(17),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(CupertinoIcons.add, size: 17, color: Colors.white),
              const SizedBox(width: 5),
              Text(
                l.newDocument,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Popover mit großen Kacheln (Notizbuch, Schnellnotiz, Importieren)
/// und einer Liste weiterer Einträge.
Future<void> showNewItemPopover(
  BuildContext anchor, {
  required VoidCallback onNotebook,
  required VoidCallback onQuickNote,
  required VoidCallback onImport,
  required VoidCallback onFolder,
}) {
  return showAnchoredPanel<void>(
    anchor,
    width: 360,
    builder: (ctx) {
      final l = AppLocalizations.of(ctx);
      void run(VoidCallback f) {
        Navigator.of(ctx).pop();
        Haptics.light();
        f();
      }

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _BigTile(
                  icon: CupertinoIcons.book_fill,
                  color: const Color(0xFF2F6FED),
                  label: l.newNotebook,
                  onTap: () => run(onNotebook),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _BigTile(
                  icon: CupertinoIcons.bolt_fill,
                  color: const Color(0xFFF2A516),
                  label: l.quickNote,
                  onTap: () => run(onQuickNote),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _BigTile(
                  icon: CupertinoIcons.square_arrow_down_fill,
                  color: const Color(0xFF34A853),
                  label: l.importItem,
                  onTap: () => run(onImport),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _ListRow(
            icon: CupertinoIcons.folder_fill_badge_plus,
            label: l.newFolder,
            onTap: () => run(onFolder),
          ),
        ],
      );
    },
  );
}

class _BigTile extends StatefulWidget {
  const _BigTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  State<_BigTile> createState() => _BigTileState();
}

class _BigTileState extends State<_BigTile> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final bg = context.isDark
        ? const Color(0xFF3A3A3C)
        : const Color(0xFFF2F2F7);
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 120),
        scale: _down ? 0.95 : 1,
        child: Container(
          height: 96,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(widget.icon, color: Colors.white, size: 22),
              ),
              const SizedBox(height: 8),
              Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: context.label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ListRow extends StatelessWidget {
  const _ListRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      minimumSize: Size.zero,
      onPressed: onTap,
      child: Row(
        children: [
          Icon(icon, size: 22, color: context.accent),
          const SizedBox(width: 14),
          Text(label, style: TextStyle(fontSize: 16, color: context.label)),
        ],
      ),
    );
  }
}
