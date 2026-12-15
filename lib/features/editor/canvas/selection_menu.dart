import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../editor_controller.dart';
import '../elements/page_element.dart';
import '../tool_settings.dart';
import '../toolbar/editor_theme.dart';
import '../toolbar/panels.dart';
import 'crop_dialog.dart';

/// Kleine dunkle Leiste über einer Lasso-Auswahl: Text bearbeiten,
/// Ausschneiden, Kopieren, Duplizieren, Drehen, Zuschneiden, Farbe,
/// Füllung, Löschen.
class SelectionMenu extends ConsumerWidget {
  const SelectionMenu({super.key, required this.controller});
  final EditorController controller;

  static const _fills = <int>[
    0,
    0xFFFFF1A8,
    0xFFCDF3C4,
    0xFFC9E6FB,
    0xFFFFD3E2,
    0xFFE3D5FF,
    0xFFFFFFFF,
    0xFF1D1D1F,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = controller;
    final sel = c.selection;
    final text = sel.singleText;
    final image = sel.singleImage;
    final hasRecolorable =
        sel.strokes.isNotEmpty ||
        sel.elements.any((e) => e is TextElement || e is ShapeElement);
    final hasShapes = sel.elements.any((e) => e is ShapeElement && !e.isLine);

    Widget item(
      IconData icon,
      String tip,
      void Function(BuildContext ctx) onTap, {
      bool destructive = false,
    }) => Builder(
      builder: (ctx) => BarButton(
        icon: icon,
        tooltip: tip,
        size: 38,
        iconSize: 19,
        color: destructive ? EditorColors.danger : null,
        onTap: () {
          Haptics.light();
          onTap(ctx);
        },
      ),
    );

    final items = <Widget>[
      if (text != null)
        item(LucideIcons.textCursorInput, l.editText, (_) {
          final pageId = sel.pageId!;
          ref.read(toolSettingsProvider.notifier).selectTool(EditorTool.text);
          c.clearSelection();
          c.startText(pageId, text.rect.center, ref.read(toolSettingsProvider));
        }),
      item(LucideIcons.scissors, l.cut, (_) => c.cutSelection()),
      item(LucideIcons.copy, l.copy, (_) => c.copySelection()),
      item(LucideIcons.copyPlus, l.duplicate, (_) => c.duplicateSelection()),
      item(LucideIcons.rotateCw, l.rotate, (_) {
        c.rotateSelection(math.pi / 2);
        c.commitSelectionTransform();
      }),
      if (image != null)
        item(LucideIcons.crop, l.crop, (ctx) async {
          final img = c.image(image.assetId);
          if (img == null) return;
          final r = await showCropDialog(ctx, img, image.crop);
          if (r != null) c.cropSelectedImage(r);
        }),
      if (hasRecolorable)
        item(LucideIcons.palette, l.color, (ctx) {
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
      if (hasShapes)
        item(LucideIcons.paintBucket, l.fillColor, (ctx) {
          showAnchoredPanel<void>(
            ctx,
            builder: (pctx) => ColorGrid(
              colors: _fills,
              selected: null,
              onPick: (col) {
                c.fillSelection(col);
                Navigator.of(pctx).pop();
              },
            ),
          );
        }),
      item(
        LucideIcons.trash2,
        l.delete,
        (_) => c.deleteSelection(),
        destructive: true,
      ),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: EditorColors.popover,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: EditorColors.hairline),
        boxShadow: const [
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: items),
    );
  }
}
