import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';
import '../../../data/providers.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../../models/enums.dart';
import '../../paper/paper_painter.dart';
import 'cover_picker_sheet.dart';
import 'notebook_cover.dart';
import 'popover_menu.dart';

/// Öffnet das Blatt „Neues Notizbuch“ und liefert die neue ID zurück.
Future<String?> showNewNotebookSheet(BuildContext context, {String? folderId}) {
  return showFormSheet<String>(
    context,
    maxWidth: 680,
    maxHeight: 820,
    builder: (_) => _NewNotebookSheet(folderId: folderId),
  );
}

String templateLabel(AppLocalizations l, PaperTemplate t) => switch (t) {
  PaperTemplate.blank => l.templateBlank,
  PaperTemplate.lined => l.templateLined,
  PaperTemplate.grid => l.templateGrid,
  PaperTemplate.dotted => l.templateDotted,
  PaperTemplate.planner => l.templatePlanner,
};

String formatLabel(AppLocalizations l, PaperFormat f) => switch (f) {
  PaperFormat.a4Portrait => l.formatA4Portrait,
  PaperFormat.a4Landscape => l.formatA4Landscape,
  PaperFormat.letterPortrait => l.formatLetter,
  PaperFormat.a5Portrait => l.formatA5,
};

PlannerLabels plannerLabels(BuildContext context) {
  final l = AppLocalizations.of(context);
  final de = Localizations.localeOf(context).languageCode == 'de';
  return PlannerLabels(
    week: l.plannerWeek,
    notes: l.plannerNotes,
    days: de
        ? const [
            'Montag',
            'Dienstag',
            'Mittwoch',
            'Donnerstag',
            'Freitag',
            'Samstag',
            'Sonntag',
          ]
        : const [
            'Monday',
            'Tuesday',
            'Wednesday',
            'Thursday',
            'Friday',
            'Saturday',
            'Sunday',
          ],
  );
}

class _NewNotebookSheet extends ConsumerStatefulWidget {
  const _NewNotebookSheet({this.folderId});
  final String? folderId;

  @override
  ConsumerState<_NewNotebookSheet> createState() => _NewNotebookSheetState();
}

class _NewNotebookSheetState extends ConsumerState<_NewNotebookSheet> {
  final _title = TextEditingController();
  CoverPattern _pattern = CoverPattern.linen;
  int _color = kCoverColors[1].toARGB32();
  PaperTemplate _template = PaperTemplate.lined;
  PaperFormat _format = PaperFormat.a4Portrait;
  int _paperColor = kPaperColors.first.toARGB32();
  bool _creating = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_creating) return;
    setState(() => _creating = true);
    final l = AppLocalizations.of(context);
    final title = _title.text.trim().isEmpty
        ? l.untitledNotebook
        : _title.text.trim();
    final id = await ref
        .read(repositoryProvider)
        .createNotebook(
          title: title,
          folderId: widget.folderId,
          coverPattern: _pattern,
          coverColor: _color,
          template: _template,
          format: _format,
          paperColor: _paperColor,
        );
    Haptics.medium();
    if (mounted) Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final labels = plannerLabels(context);

    Widget section(String title, Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              title.toUpperCase(),
              style: TextStyle(
                fontSize: 13,
                letterSpacing: 0.3,
                color: context.secondaryLabel,
              ),
            ),
          ),
          child,
        ],
      ),
    );

    return Column(
      children: [
        SheetHeader(
          title: l.createNotebookTitle,
          leading: CupertinoButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l.cancel),
          ),
          trailing: CupertinoButton(
            onPressed: _creating ? null : _create,
            child: Text(
              l.create,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 92,
                    child: NotebookCover(
                      pattern: _pattern,
                      color: Color(_color),
                      title: _title.text.isEmpty ? null : _title.text,
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: CupertinoTextField(
                      controller: _title,
                      placeholder: l.untitledNotebook,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      style: TextStyle(fontSize: 20, color: context.label),
                      decoration: BoxDecoration(
                        color: context.surface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      clearButtonMode: OverlayVisibilityMode.editing,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _create(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              section(
                l.cover,
                CoverSelector(
                  pattern: _pattern,
                  color: _color,
                  onChanged: (p, c) => setState(() {
                    _pattern = p;
                    _color = c;
                  }),
                ),
              ),
              section(
                l.format,
                SizedBox(
                  width: double.infinity,
                  child: CupertinoSlidingSegmentedControl<PaperFormat>(
                    groupValue: _format,
                    children: {
                      for (final f in PaperFormat.values)
                        f: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            formatLabel(l, f),
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                    },
                    onValueChanged: (f) {
                      if (f == null) return;
                      Haptics.selection();
                      setState(() => _format = f);
                    },
                  ),
                ),
              ),
              section(
                l.paper,
                LayoutBuilder(
                  builder: (context, c) {
                    final count = c.maxWidth > 520 ? 5 : 3;
                    final w = (c.maxWidth - (count - 1) * 14) / count;
                    return Wrap(
                      spacing: 14,
                      runSpacing: 16,
                      children: [
                        for (final t in PaperTemplate.values)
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
                                    duration: const Duration(milliseconds: 160),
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
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x14000000),
                                            blurRadius: 4,
                                            offset: Offset(0, 1),
                                          ),
                                        ],
                                      ),
                                      child: PaperPreview(
                                        template: t,
                                        format: _format,
                                        paperColor: Color(_paperColor),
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
              ),
              section(
                l.paperColor,
                Wrap(
                  spacing: 14,
                  children: [
                    for (final c in kPaperColors)
                      GestureDetector(
                        onTap: () {
                          Haptics.selection();
                          setState(() => _paperColor = c.toARGB32());
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: c.toARGB32() == _paperColor
                                  ? context.accent
                                  : context.separator,
                              width: c.toARGB32() == _paperColor ? 3 : 1,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
