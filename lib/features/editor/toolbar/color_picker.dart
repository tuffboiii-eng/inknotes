import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../tool_settings.dart';
import 'editor_theme.dart';

/// Runder Farbpunkt (dunkles Design).
class Swatch extends StatelessWidget {
  const Swatch({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
    this.size = 28,
    this.onLongPress,
  });

  final int color;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Color(color);
    return GestureDetector(
      onTap: () {
        Haptics.selection();
        onTap();
      },
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        width: size,
        height: size,
        padding: EdgeInsets.all(selected ? 3 : 0),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? Colors.white : Colors.transparent,
            width: 2,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: c,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
          ),
        ),
      ),
    );
  }
}

/// Farbauswahl für Popover: Palette, zuletzt benutzt, Favoriten und eine
/// eigene Farbe (Farbfläche, Farbton, HEX-Eingabe).
class ColorSection extends ConsumerStatefulWidget {
  const ColorSection({
    super.key,
    required this.current,
    required this.palette,
    required this.onPick,
    this.title,
  });

  final int current;
  final List<int> palette;
  final ValueChanged<int> onPick;
  final String? title;

  @override
  ConsumerState<ColorSection> createState() => _ColorSectionState();
}

/// Wenige Hauptfarben einer Palette (eine Reihe); der Rest liegt im Raster.
List<int> mainColorsOf(List<int> palette) {
  const ink = [0, 6, 12, 10, 14, 15, 17];
  const hl = [0, 2, 4, 6, 7, 5];
  final idx = identical(palette, kInkPalette)
      ? ink
      : identical(palette, kHighlighterPalette)
      ? hl
      : [for (var i = 0; i < palette.length && i < 8; i++) i];
  return [
    for (final i in idx)
      if (i < palette.length) palette[i],
  ];
}

class _ColorSectionState extends ConsumerState<ColorSection> {
  bool _custom = false;
  bool _grid = false;

  void _pick(int c) {
    widget.onPick(c);
    final n = ref.read(toolSettingsProvider.notifier);
    n.update((s) {
      final r = [c, ...s.recentColors.where((x) => x != c)];
      return s.copyWith(recentColors: r.length > 10 ? r.sublist(0, 10) : r);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = ref.watch(toolSettingsProvider);
    final n = ref.read(toolSettingsProvider.notifier);
    final current = widget.current;
    final fav = t.favoriteColors.contains(current);

    Widget row(List<int> colors) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in colors)
          Swatch(color: c, selected: c == current, onTap: () => _pick(c)),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        PopoverLabel(
          widget.title ?? l.color,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MiniIcon(
                icon: fav ? Icons.star_rounded : LucideIcons.star,
                tooltip: fav ? l.removeFavoriteColor : l.saveFavoriteColor,
                color: fav ? const Color(0xFFFFC940) : null,
                onTap: () => n.toggleFavorite(current),
              ),
              const SizedBox(width: 4),
              _MiniIcon(
                icon: LucideIcons.pipette,
                tooltip: l.customColor,
                color: _custom ? EditorColors.accent : null,
                onTap: () => setState(() => _custom = !_custom),
              ),
            ],
          ),
        ),
        // Nur ein paar Hauptfarben; alle weiteren im Raster (Symbol oben).
        Row(
          children: [
            Expanded(child: row(mainColorsOf(widget.palette))),
            _GridButton(
              open: _grid,
              tooltip: l.allColors,
              onTap: () => setState(() => _grid = !_grid),
            ),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _grid
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    _ColorGrid(
                      colors: widget.palette,
                      current: current,
                      onPick: _pick,
                    ),
                    if (t.favoriteColors.isNotEmpty) ...[
                      PopoverLabel(l.favoriteColors),
                      row(t.favoriteColors),
                    ],
                    if (t.recentColors.isNotEmpty) ...[
                      PopoverLabel(l.recentColors),
                      row(t.recentColors.take(8).toList()),
                    ],
                  ],
                )
              : const SizedBox(width: double.infinity),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _custom
              ? Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: CustomColorPicker(color: current, onChanged: _pick),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// Knopf „alle Farben“ neben den Hauptfarben.
class _GridButton extends StatelessWidget {
  const _GridButton({
    required this.open,
    required this.tooltip,
    required this.onTap,
  });
  final bool open;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: GestureDetector(
      onTap: () {
        Haptics.selection();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: open ? EditorColors.accentSoft : Colors.transparent,
          border: Border.all(
            color: open ? EditorColors.accent : Colors.white24,
            width: 1.5,
          ),
        ),
        child: Icon(
          LucideIcons.grid3x3,
          size: 14,
          color: open ? EditorColors.accent : EditorColors.icon,
        ),
      ),
    ),
  );
}

/// Alle Farben als Raster (Kacheln ohne Abstand, wie ein Farbfeld).
class _ColorGrid extends StatelessWidget {
  const _ColorGrid({
    required this.colors,
    required this.current,
    required this.onPick,
  });
  final List<int> colors;
  final int current;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    const cols = 8;
    final rows = (colors.length / cols).ceil();
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Column(
        children: [
          for (var r = 0; r < rows; r++)
            Row(
              children: [
                for (var c = 0; c < cols; c++)
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1.25,
                      child: r * cols + c < colors.length
                          ? GestureDetector(
                              onTap: () {
                                Haptics.selection();
                                onPick(colors[r * cols + c]);
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Color(colors[r * cols + c]),
                                  border: colors[r * cols + c] == current
                                      ? Border.all(
                                          color: Colors.white,
                                          width: 2.5,
                                        )
                                      : null,
                                ),
                              ),
                            )
                          : const SizedBox(),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _MiniIcon extends StatelessWidget {
  const _MiniIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Haptics.selection();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(icon, size: 17, color: color ?? EditorColors.iconMuted),
      ),
    ),
  );
}

/// Eigene Farbe: Sättigung/Helligkeit-Fläche, Farbton-Leiste, HEX-Feld.
class CustomColorPicker extends StatefulWidget {
  const CustomColorPicker({
    super.key,
    required this.color,
    required this.onChanged,
  });

  final int color;
  final ValueChanged<int> onChanged;

  @override
  State<CustomColorPicker> createState() => _CustomColorPickerState();
}

class _CustomColorPickerState extends State<CustomColorPicker> {
  late HSVColor _hsv = HSVColor.fromColor(Color(widget.color));
  late final _hex = TextEditingController(text: _hexOf(widget.color));

  static String _hexOf(int c) =>
      (c & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  @override
  void didUpdateWidget(CustomColorPicker old) {
    super.didUpdateWidget(old);
    if (old.color != widget.color &&
        _hsv.toColor().toARGB32() != widget.color) {
      _hsv = HSVColor.fromColor(Color(widget.color));
      _hex.text = _hexOf(widget.color);
    }
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _set(HSVColor hsv, {bool commit = false}) {
    setState(() => _hsv = hsv);
    final c = hsv.toColor().toARGB32() | 0xFF000000;
    _hex.text = _hexOf(c);
    if (commit) widget.onChanged(c);
  }

  void _svAt(Offset p, Size size, {bool commit = false}) {
    final s = (p.dx / size.width).clamp(0.0, 1.0);
    final v = 1 - (p.dy / size.height).clamp(0.0, 1.0);
    _set(_hsv.withSaturation(s).withValue(v), commit: commit);
  }

  void _hueAt(Offset p, double width, {bool commit = false}) {
    _set(_hsv.withHue((p.dx / width).clamp(0.0, 1.0) * 359.9), commit: commit);
  }

  void _submitHex(String v) {
    final cleaned = v.replaceAll('#', '').trim();
    if (cleaned.length != 6) return;
    final parsed = int.tryParse(cleaned, radix: 16);
    if (parsed == null) return;
    final c = 0xFF000000 | parsed;
    setState(() => _hsv = HSVColor.fromColor(Color(c)));
    widget.onChanged(c);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final size = Size(c.maxWidth, 140);
            return GestureDetector(
              onPanDown: (d) => _svAt(d.localPosition, size),
              onPanUpdate: (d) => _svAt(d.localPosition, size),
              onPanEnd: (_) => _set(_hsv, commit: true),
              onTapUp: (d) => _svAt(d.localPosition, size, commit: true),
              child: CustomPaint(size: size, painter: _SvPainter(_hsv)),
            );
          },
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, c) => GestureDetector(
            onPanDown: (d) => _hueAt(d.localPosition, c.maxWidth),
            onPanUpdate: (d) => _hueAt(d.localPosition, c.maxWidth),
            onPanEnd: (_) => _set(_hsv, commit: true),
            onTapUp: (d) => _hueAt(d.localPosition, c.maxWidth, commit: true),
            child: CustomPaint(
              size: Size(c.maxWidth, 22),
              painter: _HuePainter(_hsv.hue),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: _hsv.toColor(),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: Colors.white24),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              '#',
              style: TextStyle(color: EditorColors.textMuted, fontSize: 16),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: TextField(
                controller: _hex,
                style: const TextStyle(
                  color: EditorColors.text,
                  fontSize: 15,
                  letterSpacing: 1,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F#]')),
                  LengthLimitingTextInputFormatter(7),
                ],
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: Colors.black.withValues(alpha: 0.25),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (v) {
                  if (v.replaceAll('#', '').length == 6) _submitHex(v);
                },
                onSubmitted: _submitHex,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SvPainter extends CustomPainter {
  _SvPainter(this.hsv);
  final HSVColor hsv;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(10),
    );
    canvas.save();
    canvas.clipRRect(r);
    final hue = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor();
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(colors: [Colors.white, hue])
            .createShader(Offset.zero & size),
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black],
        ).createShader(Offset.zero & size),
    );
    canvas.restore();
    final p = Offset(
      hsv.saturation * size.width,
      (1 - hsv.value) * size.height,
    );
    canvas.drawCircle(
      p,
      9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white,
    );
    canvas.drawCircle(
      p,
      10.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black38,
    );
  }

  @override
  bool shouldRepaint(_SvPainter old) => old.hsv != hsv;
}

class _HuePainter extends CustomPainter {
  _HuePainter(this.hue);
  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..shader = LinearGradient(
          colors: [
            for (var h = 0; h <= 360; h += 60)
              HSVColor.fromAHSV(
                1,
                h.toDouble().clamp(0, 359.9),
                1,
                1,
              ).toColor(),
          ],
        ).createShader(Offset.zero & size),
    );
    final x = hue / 360 * size.width;
    canvas.drawCircle(
      Offset(
        x.clamp(size.height / 2, size.width - size.height / 2),
        size.height / 2,
      ),
      size.height / 2 - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_HuePainter old) => old.hue != hue;
}
