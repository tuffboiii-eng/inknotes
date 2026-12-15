import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../../models/enums.dart';
import '../../library/widgets/new_notebook_sheet.dart';
import '../../library/widgets/popover_menu.dart';
import '../../paper/paper_painter.dart';

/// Ergebnis der Vorlagen-Auswahl.
class TemplateChoice {
  const TemplateChoice(this.template, this.paperColor, this.allPages);
  final PaperTemplate template;
  final int paperColor;
  final bool allPages;
}

Future<TemplateChoice?> showTemplateSheet(
  BuildContext context, {
  required PaperTemplate template,
  required int paperColor,
  required bool landscape,
}) {
  return showFormSheet<TemplateChoice>(
    context,
    maxWidth: 600,
    maxHeight: 640,
    builder: (_) => _TemplateSheet(
      template: template,
      paperColor: paperColor,
      landscape: landscape,
    ),
  );
}

class _TemplateSheet extends StatefulWidget {
  const _TemplateSheet({
    required this.template,
    required this.paperColor,
    required this.landscape,
  });

  final PaperTemplate template;
  final int paperColor;
  final bool landscape;

  @override
  State<_TemplateSheet> createState() => _TemplateSheetState();
}

class _TemplateSheetState extends State<_TemplateSheet> {
  late PaperTemplate _template = widget.template;
  late int _color = widget.paperColor;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final labels = plannerLabels(context);
    final format = widget.landscape
        ? PaperFormat.a4Landscape
        : PaperFormat.a4Portrait;

    return Column(
      children: [
        SheetHeader(
          title: l.changeTemplate,
          leading: CupertinoButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
          trailing: CupertinoButton(
            onPressed: () =>
                Navigator.of(context)
                    .pop(TemplateChoice(_template, _color, _all)),
            child: Text(
              l.apply,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            children: [
              SizedBox(
                width: double.infinity,
                child: CupertinoSlidingSegmentedControl<bool>(
                  groupValue: _all,
                  children: {
                    false: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        l.thisPage,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    true: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        l.allPages,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  },
                  onValueChanged: (v) => setState(() => _all = v ?? false),
                ),
              ),
              const SizedBox(height: 22),
              LayoutBuilder(
                builder: (context, c) {
                  final count = c.maxWidth > 480 ? 5 : 3;
                  final w = (c.maxWidth - (count - 1) * 14) / count;
                  return Wrap(
                    spacing: 14,
                    runSpacing: 16,
                    children: [
                      for (final t in PaperTemplate.selectable)
                        GestureDetector(
                          onTap: () {
                            Haptics.selection();
                            setState(() => _template = t);
                          },
                          child: SizedBox(
                            width: w,
                            child: Column(
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  curve: Curves.easeOut,
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: t == _template
                                          ? context.accent
                                          : Colors.transparent,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color: context.separator,
                                        width: 0.5,
                                      ),
                                    ),
                                    child: PaperPreview(
                                      template: t,
                                      format: format,
                                      paperColor: Color(_color),
                                      labels: labels,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  templateLabel(l, t),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: t == _template
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: t == _template
                                        ? context.accent
                                        : context.label,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 22),
              Text(
                l.paperColor.toUpperCase(),
                style: TextStyle(fontSize: 13, color: context.secondaryLabel),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 14,
                children: [
                  for (final c in kPaperColors)
                    GestureDetector(
                      onTap: () {
                        Haptics.selection();
                        setState(() => _color = c.toARGB32());
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: c.toARGB32() == _color
                                ? context.accent
                                : context.separator,
                            width: c.toARGB32() == _color ? 3 : 1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
