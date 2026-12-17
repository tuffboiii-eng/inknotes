import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/appearance.dart';
import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../l10n/gen/app_localizations.dart';
import '../editor/toolbar/color_picker.dart';

enum _Slot { header, accent, workspace, subBar, paper }

/// Einstellungen → Anpassen: Farben von Kopfleiste, Akzent, Arbeitsfläche,
/// Werkzeugleiste und Notizblock-Papier, mit Live-Vorschau.
class CustomizeSection extends ConsumerStatefulWidget {
  const CustomizeSection({super.key});

  @override
  ConsumerState<CustomizeSection> createState() => _CustomizeSectionState();
}

class _CustomizeSectionState extends ConsumerState<CustomizeSection> {
  /// Zeile, deren Regenbogen-Auswahl gerade offen ist.
  _Slot? _custom;

  int _get(Appearance a, _Slot s) => switch (s) {
    _Slot.header => a.header,
    _Slot.accent => a.accent,
    _Slot.workspace => a.workspace,
    _Slot.subBar => a.subBar,
    _Slot.paper => a.paper,
  };

  Appearance _set(Appearance a, _Slot s, int c) => switch (s) {
    _Slot.header => a.copyWith(header: c),
    _Slot.accent => a.copyWith(accent: c),
    _Slot.workspace => a.copyWith(workspace: c),
    _Slot.subBar => a.copyWith(subBar: c),
    _Slot.paper => a.copyWith(paper: c),
  };

  void _pick(_Slot s, int c) =>
      ref.read(appearanceProvider.notifier).update((a) => _set(a, s, c));

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final a = ref.watch(appearanceProvider);

    Widget row(_Slot slot, String label, IconData icon, List<int> presets) {
      final value = _get(a, slot);
      final isCustom = !presets.contains(value);
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: context.secondaryLabel),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.label,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in presets)
                  _Swatch(
                    color: c,
                    selected: c == value,
                    onTap: () {
                      Haptics.selection();
                      _pick(slot, c);
                    },
                  ),
                _Swatch(
                  color: value,
                  rainbow: true,
                  selected: isCustom || _custom == slot,
                  tooltip: l.customColor,
                  onTap: () {
                    Haptics.selection();
                    setState(() => _custom = _custom == slot ? null : slot);
                  },
                ),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _custom == slot
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: CustomColorPicker(
                        key: ValueKey(slot),
                        color: value,
                        onChanged: (c) => _pick(slot, c),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l.preview,
          style: TextStyle(fontSize: 13, color: context.secondaryLabel),
        ),
        const SizedBox(height: 6),
        AppearancePreview(appearance: a),
        row(_Slot.header, l.headerColor, LucideIcons.panelTop, kHeaderPresets),
        row(
          _Slot.paper,
          l.notepadColor,
          LucideIcons.stickyNote,
          kNotepadPresets,
        ),
        row(_Slot.accent, l.accentColor, LucideIcons.sparkles, kAccentPresets),
        row(
          _Slot.workspace,
          l.workspaceColor,
          LucideIcons.layoutDashboard,
          kWorkspacePresets,
        ),
        row(
          _Slot.subBar,
          l.subBarColor,
          LucideIcons.slidersHorizontal,
          kSubBarPresets,
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: a.isDefault
                ? null
                : () {
                    Haptics.medium();
                    setState(() => _custom = null);
                    ref.read(appearanceProvider.notifier).reset();
                  },
            icon: const Icon(LucideIcons.rotateCcw, size: 16),
            label: Text(l.resetColors),
          ),
        ),
      ],
    );
  }
}

/// Kleine Nachbildung des Editors mit den gewählten Farben.
class AppearancePreview extends StatelessWidget {
  const AppearancePreview({super.key, required this.appearance});

  final Appearance appearance;

  @override
  Widget build(BuildContext context) {
    final a = appearance;
    final header = Color(a.header);
    final accent = Color(a.accent);
    final sub = Color(a.subBar);
    final paper = Color(a.paper);
    final dark = paper.computeLuminance() < 0.3;
    final ink = dark ? const Color(0xFFE8E8EA) : const Color(0xFF24324A);
    final line = dark ? const Color(0x22FFFFFF) : const Color(0x1F3A6EA5);
    const dur = Duration(milliseconds: 260);

    Widget tool(IconData icon, {bool on = false}) => AnimatedContainer(
      duration: dur,
      width: 24,
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: on ? const Color(0xF2FFFFFF) : null,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Icon(
        icon,
        size: 14,
        color: on
            ? HSLColor.fromColor(accent)
                  .withLightness(
                    HSLColor.fromColor(accent).lightness.clamp(0.0, 0.36),
                  )
                  .toColor()
            : const Color(0xCCFFFFFF),
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: dur,
        height: 190,
        color: Color(a.workspace),
        child: Column(
          children: [
            AnimatedContainer(
              duration: dur,
              height: 36,
              color: header,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.chevronLeft,
                    size: 16,
                    color: Color(0xCCFFFFFF),
                  ),
                  const Spacer(),
                  tool(LucideIcons.lasso),
                  tool(LucideIcons.penLine, on: true),
                  tool(LucideIcons.eraser),
                  tool(LucideIcons.type),
                  tool(LucideIcons.shapes),
                  const Spacer(),
                  const Icon(
                    LucideIcons.ellipsis,
                    size: 16,
                    color: Color(0xCCFFFFFF),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            AnimatedContainer(
              duration: dur,
              height: 26,
              width: 210,
              decoration: BoxDecoration(
                color: sub,
                borderRadius: BorderRadius.circular(13),
                boxShadow: const [
                  BoxShadow(color: Color(0x44000000), blurRadius: 8),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final w in [2.0, 3.5, 5.0])
                    Container(
                      width: 14,
                      height: w,
                      decoration: BoxDecoration(
                        color: const Color(0xCCFFFFFF),
                        borderRadius: BorderRadius.circular(w),
                      ),
                    ),
                  for (final c in [0xFF1B1B1F, 0xFF2D6BE0, 0xFFE0453A])
                    Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: c == 0xFF2D6BE0
                            ? Border.all(color: accent, width: 2)
                            : Border.all(color: const Color(0x55FFFFFF)),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: AnimatedContainer(
                duration: dur,
                width: 150,
                decoration: BoxDecoration(
                  color: paper,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
                child: CustomPaint(
                  painter: _PaperPreviewPainter(line: line, ink: ink),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaperPreviewPainter extends CustomPainter {
  _PaperPreviewPainter({required this.line, required this.ink});

  final Color line;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final lp = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (var y = 18.0; y < size.height; y += 14) {
      canvas.drawLine(Offset(8, y), Offset(size.width - 8, y), lp);
    }
    final ip = Paint()
      ..color = ink
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path()..moveTo(14, 28);
    for (var i = 0; i < 9; i++) {
      final x = 14 + i * 9.0;
      path.quadraticBezierTo(x + 2.5, 18, x + 4.5, 28);
      path.quadraticBezierTo(x + 6.5, 32, x + 9, 27);
    }
    canvas.drawPath(path, ip);
    final p2 = Path()..moveTo(14, 56);
    for (var i = 0; i < 6; i++) {
      final x = 14 + i * 11.0;
      p2.quadraticBezierTo(x + 3, 44, x + 5.5, 56);
      p2.quadraticBezierTo(x + 8, 59, x + 11, 54);
    }
    canvas.drawPath(p2, ip);
  }

  @override
  bool shouldRepaint(_PaperPreviewPainter old) =>
      old.line != line || old.ink != ink;
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
    this.rainbow = false,
    this.tooltip,
  });

  final int color;
  final bool selected;
  final bool rainbow;
  final String? tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Color(color);
    final light = c.computeLuminance() > 0.6;
    Widget dot = AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 32,
      height: 32,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? context.label : const Color(0x00000000),
          width: 2,
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: rainbow ? null : c,
          gradient: rainbow
              ? const SweepGradient(
                  colors: [
                    Color(0xFFFF4D4D),
                    Color(0xFFFFC23D),
                    Color(0xFF6CD48A),
                    Color(0xFF3DC7FF),
                    Color(0xFF7A6BFF),
                    Color(0xFFFF5CC8),
                    Color(0xFFFF4D4D),
                  ],
                )
              : null,
          border: Border.all(
            color: light ? const Color(0x33000000) : const Color(0x22FFFFFF),
          ),
        ),
        child: rainbow
            ? Center(
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFFFFFFF),
                      width: 1.5,
                    ),
                  ),
                ),
              )
            : null,
      ),
    );
    dot = GestureDetector(onTap: onTap, child: dot);
    return tooltip == null ? dot : Tooltip(message: tooltip, child: dot);
  }
}
