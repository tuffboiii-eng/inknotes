import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/appearance.dart';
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
    maxWidth: 860,
    maxHeight: 940,
    builder: (_) => _NewNotebookSheet(folderId: folderId),
  );
}

String templateLabel(AppLocalizations l, PaperTemplate t) => switch (t) {
  PaperTemplate.blank => l.templateBlank,
  PaperTemplate.lined => l.templateLined,
  PaperTemplate.grid => l.templateGrid,
  PaperTemplate.dotted => l.templateDotted,
  PaperTemplate.planner => l.templatePlanner,
  PaperTemplate.cornell => l.templateCornell,
  PaperTemplate.legalPad => l.templateLegalPad,
  PaperTemplate.todo => l.templateTodo,
  PaperTemplate.monthly => l.templateMonthly,
  PaperTemplate.music => l.templateMusic,
  PaperTemplate.cover => l.templateCover,
  PaperTemplate.smallGrid => l.templateSmallGrid,
  PaperTemplate.largeGrid => l.templateLargeGrid,
  PaperTemplate.wideRuled => l.templateWideRuled,
};

String templateGroupLabel(AppLocalizations l, TemplateGroup g) => switch (g) {
  TemplateGroup.basic => l.groupBasic,
  TemplateGroup.planning => l.groupPlanning,
  TemplateGroup.music => l.groupMusic,
};

/// Name einer Papierfarbe (Reihenfolge wie [kPaperColors]).
String paperColorLabel(AppLocalizations l, int color) {
  final names = [
    l.colorWhite,
    l.colorCream,
    l.colorYellow,
    l.colorGray,
    l.colorDark,
  ];
  final i = kPaperColors.indexWhere((c) => c.toARGB32() == color);
  return i < 0 ? l.customColor : names[i];
}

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
    month: l.plannerMonth,
    todo: l.plannerTodo,
    summary: l.plannerSummary,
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

enum _Gallery { cover, paper }

class _NewNotebookSheetState extends ConsumerState<_NewNotebookSheet> {
  final _title = TextEditingController();
  CoverPattern _pattern = CoverPattern.plain;
  int _color = kCoverColors[1].toARGB32();
  PaperTemplate _template = PaperTemplate.grid;
  PaperFormat _format = PaperFormat.a4Portrait;
  late int _paperColor = ref.read(appearanceProvider).paper;
  bool _coverPage = true;
  bool _creating = false;
  _Gallery _gallery = _Gallery.paper;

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
          coverPage: _coverPage,
        );
    Haptics.medium();
    if (mounted) Navigator.of(context).pop(id);
  }

  void _setGallery(_Gallery g) {
    if (g == _gallery) return;
    Haptics.selection();
    setState(() => _gallery = g);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 700;

    final previews = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _PreviewTab(
          label: l.coverToggle.toUpperCase(),
          caption: _coverName(l),
          selected: _gallery == _Gallery.cover,
          onTap: () => _setGallery(_Gallery.cover),
          child: NotebookCover(
            pattern: _pattern,
            color: Color(_color),
            title: _title.text.isEmpty ? null : _title.text,
          ),
        ),
        const SizedBox(width: 10),
        _PreviewTab(
          label: l.paper.toUpperCase(),
          caption: templateLabel(l, _template),
          selected: _gallery == _Gallery.paper,
          onTap: () => _setGallery(_Gallery.paper),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: PaperPreview(
                template: _template,
                format: _format,
                paperColor: Color(_paperColor),
                labels: plannerLabels(context),
              ),
            ),
          ),
        ),
      ],
    );

    final settings = _settingsColumn(l);

    return Column(
      children: [
        _RoundHeader(
          title: l.createNotebookTitle,
          onClose: () => Navigator.of(context).pop(),
          onDone: _creating ? null : _create,
        ),
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                sliver: SliverToBoxAdapter(
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            previews,
                            const SizedBox(width: 18),
                            Expanded(child: settings),
                          ],
                        )
                      : Column(
                          children: [
                            previews,
                            const SizedBox(height: 18),
                            settings,
                          ],
                        ),
                ),
              ),
              SliverToBoxAdapter(
                child: Divider(
                  height: 1,
                  thickness: 0.5,
                  color: context.separator,
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 36),
                sliver: SliverToBoxAdapter(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutCubic,
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween(
                          begin: const Offset(0, 0.03),
                          end: Offset.zero,
                        ).animate(a),
                        child: child,
                      ),
                    ),
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.topCenter,
                      children: [...previous, ?current],
                    ),
                    child: _gallery == _Gallery.paper
                        ? KeyedSubtree(
                            key: const ValueKey('paper'),
                            child: _paperGallery(l),
                          )
                        : KeyedSubtree(
                            key: const ValueKey('cover'),
                            child: _coverGallery(l),
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _coverName(AppLocalizations l) {
    return _coverPage ? l.coverToggle : l.coverToggleOff;
  }

  Widget _settingsColumn(AppLocalizations l) {
    final labelStyle = TextStyle(fontSize: 16, color: context.label);
    final valueStyle = TextStyle(fontSize: 16, color: context.secondaryLabel);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Group(
          children: [
            _Row(
              label: Text(l.titleLabel, style: labelStyle),
              trailing: Expanded(
                child: CupertinoTextField.borderless(
                  controller: _title,
                  placeholder: l.untitledNotebook,
                  style: TextStyle(fontSize: 16, color: context.label),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _create(),
                ),
              ),
            ),
            _Row(
              label: Text(l.coverToggle, style: labelStyle),
              trailing: CupertinoSwitch(
                value: _coverPage,
                activeTrackColor: const Color(0xFF34C759),
                onChanged: (v) {
                  Haptics.selection();
                  setState(() => _coverPage = v);
                },
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Text(
            l.paperTemplates.toUpperCase(),
            style: TextStyle(
              fontSize: 13,
              letterSpacing: 0.3,
              color: context.secondaryLabel,
            ),
          ),
        ),
        _Group(
          children: [
            Builder(
              builder: (ctx) => _Row(
                label: Text(l.size, style: labelStyle),
                onTap: () => showPopoverMenu(ctx, [
                  for (final f in PaperFormat.values)
                    MenuAction(
                      label: formatLabel(l, f),
                      icon: f.width > f.height
                          ? CupertinoIcons.device_phone_landscape
                          : CupertinoIcons.device_phone_portrait,
                      checked: f == _format,
                      onSelected: () => setState(() => _format = f),
                    ),
                ]),
                trailing: Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          formatLabel(l, _format),
                          style: valueStyle,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        CupertinoIcons.chevron_down,
                        size: 15,
                        color: context.secondaryLabel,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Builder(
              builder: (ctx) => _Row(
                label: Text(l.paperColor, style: labelStyle),
                onTap: () => showPopoverMenu(ctx, [
                  for (final c in kPaperColors)
                    MenuAction(
                      label: paperColorLabel(l, c.toARGB32()),
                      icon: CupertinoIcons.circle_fill,
                      checked: c.toARGB32() == _paperColor,
                      onSelected: () =>
                          setState(() => _paperColor = c.toARGB32()),
                    ),
                ]),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Dot(color: Color(_paperColor), size: 24),
                    const SizedBox(width: 8),
                    Text(paperColorLabel(l, _paperColor), style: valueStyle),
                    const SizedBox(width: 6),
                    Icon(
                      CupertinoIcons.chevron_down,
                      size: 15,
                      color: context.secondaryLabel,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _paperGallery(AppLocalizations l) {
    final labels = plannerLabels(context);
    return LayoutBuilder(
      builder: (context, c) {
        final count = c.maxWidth > 640 ? 5 : (c.maxWidth > 420 ? 4 : 3);
        const gap = 18.0;
        final w = (c.maxWidth - (count - 1) * gap) / count;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final g in TemplateGroup.values) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 14, top: 4),
                child: Text(
                  templateGroupLabel(l, g),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Wrap(
                spacing: gap,
                runSpacing: 20,
                children: [
                  for (final t in g.templates)
                    _TemplateTile(
                      width: w,
                      template: t,
                      format: _format,
                      paperColor: _paperColor,
                      selected: t == _template,
                      label: templateLabel(l, t),
                      labels: labels,
                      onTap: () {
                        Haptics.selection();
                        setState(() => _template = t);
                      },
                      onColor: (color) {
                        Haptics.selection();
                        setState(() {
                          _template = t;
                          _paperColor = color;
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 26),
            ],
          ],
        );
      },
    );
  }

  Widget _coverGallery(AppLocalizations l) {
    return LayoutBuilder(
      builder: (context, c) {
        final count = c.maxWidth > 640 ? 6 : (c.maxWidth > 420 ? 4 : 3);
        const gap = 18.0;
        final w = (c.maxWidth - (count - 1) * gap) / count;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 14, top: 4),
              child: Text(
                l.covers,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ColorRow(
              selected: _color,
              onSelected: (c) {
                Haptics.selection();
                setState(() => _color = c);
              },
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: gap,
              runSpacing: 20,
              children: [
                for (final p in CoverPattern.values)
                  GestureDetector(
                    onTap: () {
                      Haptics.selection();
                      setState(() => _pattern = p);
                    },
                    child: SizedBox(
                      width: w,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: p == _pattern
                                ? context.accent
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: NotebookCover(pattern: p, color: Color(_color)),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------- Bausteine

class _RoundHeader extends StatelessWidget {
  const _RoundHeader({
    required this.title,
    required this.onClose,
    required this.onDone,
  });
  final String title;
  final VoidCallback onClose;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 72,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          Positioned(
            left: 16,
            child: _CircleButton(
              color: context.isDark
                  ? const Color(0xFF3A3A3C)
                  : const Color(0xFFE5E5EA),
              onTap: onClose,
              child: Icon(CupertinoIcons.xmark, size: 18, color: context.label),
            ),
          ),
          Positioned(
            right: 16,
            child: _CircleButton(
              color: context.accent,
              onTap: onDone,
              child: const Icon(
                CupertinoIcons.checkmark_alt,
                size: 22,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CircleButton extends StatefulWidget {
  const _CircleButton({
    required this.color,
    required this.onTap,
    required this.child,
  });
  final Color color;
  final VoidCallback? onTap;
  final Widget child;

  @override
  State<_CircleButton> createState() => _CircleButtonState();
}

class _CircleButtonState extends State<_CircleButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 120),
        scale: _down ? 0.9 : 1,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: widget.onTap == null ? 0.5 : 1,
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: widget.color,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _PreviewTab extends StatelessWidget {
  const _PreviewTab({
    required this.label,
    required this.caption,
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final String label;
  final String caption;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: 150,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        decoration: BoxDecoration(
          color: selected
              ? (context.isDark ? const Color(0xFF2C2C2E) : Colors.white)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                letterSpacing: 0.4,
                color: context.secondaryLabel,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(height: 160, child: Center(child: child)),
            const SizedBox(height: 10),
            Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: context.label,
              ),
            ),
            const SizedBox(height: 8),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: selected ? 46 : 0,
              height: 3,
              decoration: BoxDecoration(
                color: context.accent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.isDark ? const Color(0xFF2C2C2E) : Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Divider(
                  height: 0.5,
                  thickness: 0.5,
                  color: context.separator,
                ),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.trailing, this.onTap});
  final Widget label;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              label,
              const SizedBox(width: 16),
              if (trailing is Expanded || trailing is Flexible)
                trailing
              else
                const Spacer(),
              if (trailing is! Expanded && trailing is! Flexible) trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, this.size = 16, this.selected = false});
  final Color color;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? context.accent : const Color(0x33000000),
          width: selected ? 2.5 : 0.8,
        ),
      ),
    );
  }
}

class _TemplateTile extends StatelessWidget {
  const _TemplateTile({
    required this.width,
    required this.template,
    required this.format,
    required this.paperColor,
    required this.selected,
    required this.label,
    required this.labels,
    required this.onTap,
    required this.onColor,
  });

  final double width;
  final PaperTemplate template;
  final PaperFormat format;
  final int paperColor;
  final bool selected;
  final String label;
  final PlannerLabels labels;
  final VoidCallback onTap;
  final ValueChanged<int> onColor;

  // Farbpunkte unter jeder Vorlage: Weiß, Creme, Gelb, Dunkel
  static final _dots = [
    kPaperColors[0],
    kPaperColors[1],
    kPaperColors[2],
    kPaperColors[4],
  ];

  @override
  Widget build(BuildContext context) {
    final color = selected ? paperColor : kPaperColors[1].toARGB32();
    return SizedBox(
      width: width,
      child: Column(
        children: [
          GestureDetector(
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: selected ? context.accent : Colors.transparent,
                  width: 2.5,
                ),
              ),
              child: AnimatedScale(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                scale: selected ? 1.0 : 0.97,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1F000000),
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: PaperPreview(
                      template: template,
                      format: format,
                      paperColor: Color(color),
                      labels: labels,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected ? context.accent : context.label,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final c in _dots)
                GestureDetector(
                  onTap: () => onColor(c.toARGB32()),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: _Dot(
                      color: c,
                      size: 16,
                      selected: selected && c.toARGB32() == paperColor,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
