import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../../models/enums.dart';
import 'notebook_cover.dart';
import 'popover_menu.dart';

class CoverChoice {
  const CoverChoice(this.pattern, this.color);
  final CoverPattern pattern;
  final int color;
}

Future<CoverChoice?> showCoverPicker(
  BuildContext context, {
  required int pattern,
  required int color,
}) {
  return showFormSheet<CoverChoice>(
    context,
    maxWidth: 560,
    maxHeight: 560,
    builder: (_) => _CoverPickerSheet(
      initialPattern:
          CoverPattern.values[pattern.clamp(0, CoverPattern.values.length - 1)],
      initialColor: color,
    ),
  );
}

class _CoverPickerSheet extends StatefulWidget {
  const _CoverPickerSheet({
    required this.initialPattern,
    required this.initialColor,
  });
  final CoverPattern initialPattern;
  final int initialColor;

  @override
  State<_CoverPickerSheet> createState() => _CoverPickerSheetState();
}

class _CoverPickerSheetState extends State<_CoverPickerSheet> {
  late CoverPattern _pattern = widget.initialPattern;
  late int _color = widget.initialColor;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      children: [
        SheetHeader(
          title: l.changeCover,
          leading: CupertinoButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
          trailing: CupertinoButton(
            onPressed: () =>
                Navigator.of(context).pop(CoverChoice(_pattern, _color)),
            child: Text(
              l.done,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              CoverSelector(
                pattern: _pattern,
                color: _color,
                onChanged: (p, c) => setState(() {
                  _pattern = p;
                  _color = c;
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Auswahl von Muster und Farbe – wiederverwendet im „Neues Notizbuch“-Blatt.
class CoverSelector extends StatelessWidget {
  const CoverSelector({
    super.key,
    required this.pattern,
    required this.color,
    required this.onChanged,
  });

  final CoverPattern pattern;
  final int color;
  final void Function(CoverPattern pattern, int color) onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 128,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: CoverPattern.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (context, i) {
              final p = CoverPattern.values[i];
              final selected = p == pattern;
              return GestureDetector(
                onTap: () {
                  Haptics.selection();
                  onChanged(p, color);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: selected ? context.accent : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                  child: SizedBox(
                    width: 88,
                    child: NotebookCover(pattern: p, color: Color(color)),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        ColorRow(selected: color, onSelected: (c) => onChanged(pattern, c)),
      ],
    );
  }
}

class ColorRow extends StatelessWidget {
  const ColorRow({super.key, required this.selected, required this.onSelected});
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final c in kCoverColors)
          GestureDetector(
            onTap: () {
              Haptics.selection();
              onSelected(c.toARGB32());
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(
                  color: c.toARGB32() == selected
                      ? context.label.withValues(alpha: 0.85)
                      : Colors.transparent,
                  width: 3,
                ),
              ),
              child: c.toARGB32() == selected
                  ? const Icon(
                      CupertinoIcons.checkmark_alt,
                      color: Colors.white,
                      size: 18,
                    )
                  : null,
            ),
          ),
      ],
    );
  }
}

Future<int?> showColorPicker(BuildContext context, int current) {
  return showFormSheet<int>(
    context,
    maxWidth: 420,
    maxHeight: 260,
    builder: (ctx) {
      final l = AppLocalizations.of(ctx);
      return Column(
        children: [
          SheetHeader(
            title: l.changeColor,
            leading: CupertinoButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l.cancel),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: ColorRow(
              selected: current,
              onSelected: (c) => Navigator.of(ctx).pop(c),
            ),
          ),
        ],
      );
    },
  );
}
