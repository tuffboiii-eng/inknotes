import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../toolbar/editor_theme.dart';
import 'accessory_state.dart';

/// Inhalt des Zubehör-Popovers: oben „Zubehör“ (Lineal, Zoom-Ansicht,
/// Aufnahme, Zeitmesser), daneben „Anpassen“ – dort kommt Zubehör als
/// eigener Knopf in die Werkzeugleiste oder wieder heraus.
class AccessoriesPopover extends ConsumerStatefulWidget {
  const AccessoriesPopover({super.key, required this.onDone});

  /// Schließt das Popover (nach der Auswahl eines Zubehörs).
  final VoidCallback onDone;

  @override
  ConsumerState<AccessoriesPopover> createState() => _AccessoriesPopoverState();
}

class _AccessoriesPopoverState extends ConsumerState<AccessoriesPopover> {
  bool _customize = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CupertinoSlidingSegmentedControl<bool>(
          groupValue: _customize,
          backgroundColor: Colors.white.withValues(alpha: 0.08),
          thumbColor: EditorColors.popoverRaised,
          children: {
            false: _seg(l.toolAccessories, key: 'acc-tab-tools'),
            true: _seg(l.accCustomize, key: 'acc-tab-customize'),
          },
          onValueChanged: (v) => setState(() => _customize = v ?? false),
        ),
        const SizedBox(height: 12),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _customize ? _customizeList(l) : _grid(l),
        ),
      ],
    );
  }

  Widget _seg(String text, {required String key}) => Padding(
    key: ValueKey(key),
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Text(
      text,
      style: const TextStyle(fontSize: 13, color: EditorColors.text),
    ),
  );

  Widget _grid(AppLocalizations l) {
    final s = AccessoryState.instance;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.55,
        children: [
          for (final a in Accessory.values)
            _Tile(
              key: ValueKey('acc-tile-${a.name}'),
              icon: accessoryIcon(a),
              label: accessoryLabel(l, a),
              hint: accessoryHint(l, a),
              active: s.isActive(a),
              onTap: () {
                s.toggle(a);
                widget.onDone();
              },
            ),
        ],
      ),
    );
  }

  Widget _customizeList(AppLocalizations l) {
    final pinned = ref.watch(pinnedAccessoriesProvider);
    final n = ref.read(pinnedAccessoriesProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l.accCustomizeHint,
          style: const TextStyle(fontSize: 12, color: EditorColors.textMuted),
        ),
        const SizedBox(height: 8),
        for (final a in Accessory.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    accessoryIcon(a),
                    size: 17,
                    color: EditorColors.icon,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    accessoryLabel(l, a),
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
                _PinButton(
                  key: ValueKey('acc-pin-${a.name}'),
                  pinned: pinned.contains(a),
                  addLabel: l.accAdd,
                  removeLabel: l.accRemove,
                  onTap: () => n.setPinned(a, !pinned.contains(a)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.icon,
    required this.label,
    required this.hint,
    required this.active,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final String hint;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: active
              ? EditorColors.accent.withValues(alpha: 0.18)
              : Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? EditorColors.accent : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: active ? EditorColors.accent : EditorColors.icon,
                ),
                const Spacer(),
                if (active)
                  Icon(LucideIcons.check, size: 15, color: EditorColors.accent),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: EditorColors.text,
                  ),
                ),
                Text(
                  hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: EditorColors.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PinButton extends StatelessWidget {
  const _PinButton({
    super.key,
    required this.pinned,
    required this.addLabel,
    required this.removeLabel,
    required this.onTap,
  });
  final bool pinned;
  final String addLabel;
  final String removeLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = pinned ? EditorColors.danger : EditorColors.accent;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              pinned ? LucideIcons.minus : LucideIcons.plus,
              size: 14,
              color: color,
            ),
            const SizedBox(width: 4),
            Text(
              pinned ? removeLabel : addLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
