import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../editor_controller.dart';
import '../elements/page_element.dart';
import '../tool_settings.dart';
import '../toolbar/panels.dart';

/// Kleine schwebende Leiste über einer Lasso-Auswahl.
class SelectionMenu extends ConsumerWidget {
  const SelectionMenu({super.key, required this.controller});
  final EditorController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = controller;
    final text = c.selection.singleText;
    // Farbe ändern geht bei Strichen und Textboxen (nicht bei Bildern).
    final hasRecolorable =
        c.selection.strokes.isNotEmpty ||
        c.selection.elements.any((e) => e is TextElement);

    Widget item(String label, VoidCallback onTap, {bool destructive = false}) =>
        CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          minimumSize: const Size(0, 40),
          onPressed: () {
            Haptics.light();
            onTap();
          },
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14.5,
              color: destructive ? AppColors.destructive : context.label,
            ),
          ),
        );

    Widget sep() => Container(width: 0.5, height: 22, color: context.separator);

    final items = <Widget>[
      if (text != null)
        item(l.editText, () {
          final pageId = c.selection.pageId!;
          ref.read(toolSettingsProvider.notifier).selectTool(EditorTool.text);
          c.clearSelection();
          c.startText(pageId, text.rect.center, ref.read(toolSettingsProvider));
        }),
      item(l.cut, c.cutSelection),
      item(l.copy, c.copySelection),
      item(l.duplicate, c.duplicateSelection),
      if (hasRecolorable)
        Builder(
          builder: (ctx) => item(l.color, () {
            showAnchoredPanel<void>(
              ctx,
              builder: (pctx) => ColorGrid(
                colors: kInkPalette,
                selected: null,
                onPick: (col) {
                  c.recolorSelection(col);
                  Navigator.of(pctx).pop();
                },
              ),
            );
          }),
        ),
      item(l.delete, c.deleteSelection, destructive: true),
    ];

    return PanelSurface(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) sep(),
            items[i],
          ],
        ],
      ),
    );
  }
}
