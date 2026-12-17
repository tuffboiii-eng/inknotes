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
                icon: LucideIcons.rainbow,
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

/// Eigene Farbe: ein Regenbogenfeld (links nach rechts die Farbtöne, oben
/// hell, unten dunkel) und daneben eine Graustufen-Leiste. Antippen oder
/// Ziehen wählt die Farbe – ohne Zahlenwerte.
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
  static const _height = 168.0;
  static const _greyWidth = 26.0;
  static const _gap = 8.0;

  late int _color = widget.color | 0xFF000000;

  /// Gewählte Stelle (relativ 0…1) und ob sie in der Grau-Leiste liegt.
  late Offset _pos;
  late bool _grey;

  @override
  void initState() {
    super.initState();
    _locate(_color);
  }

  void _locate(int color) {
    final hsl = HSLColor.fromColor(Color(color));
    _grey = hsl.saturation < 0.15;
    _pos = Offset(_grey ? 0.5 : hsl.hue / 360, 1 - hsl.lightness);
  }

  @override
  void didUpdateWidget(CustomColorPicker old) {
    super.didUpdateWidget(old);
    if (old.color != widget.color && (widget.color | 0xFF000000) != _color) {
      _color = widget.color | 0xFF000000;
      _locate(_color);
    }
  }

  static int _rainbow(double x, double y) => HSLColor.fromAHSL(
    1,
    (x * 360).clamp(0, 359.9),
    1,
    (1 - y).clamp(0.0, 1.0),
  ).toColor().toARGB32();

  static int _greyAt(double y) {
    final v = ((1 - y).clamp(0.0, 1.0) * 255).round();
    return 0xFF000000 | (v << 16) | (v << 8) | v;
  }

  void _at(Offset p, double width, {bool commit = false}) {
    final rainbowW = width - _greyWidth - _gap;
    final y = (p.dy / _height).clamp(0.0, 1.0);
    final int c;
    if (p.dx > rainbowW + _gap / 2) {
      _grey = true;
      _pos = Offset(0.5, y);
      c = _greyAt(y);
    } else {
      _grey = false;
      final x = (p.dx / rainbowW).clamp(0.0, 1.0);
      _pos = Offset(x, y);
      c = _rainbow(x, y);
    }
    setState(() => _color = c);
    if (commit) widget.onChanged(c);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        return GestureDetector(
          onPanDown: (d) => _at(d.localPosition, w),
          onPanUpdate: (d) => _at(d.localPosition, w),
          onPanEnd: (_) => widget.onChanged(_color),
          onTapUp: (d) => _at(d.localPosition, w, commit: true),
          child: CustomPaint(
            size: Size(w, _height),
            painter: _RainbowPainter(
              pos: _pos,
              grey: _grey,
              color: Color(_color),
              greyWidth: _greyWidth,
              gap: _gap,
            ),
          ),
        );
      },
    );
  }
}

class _RainbowPainter extends CustomPainter {
  _RainbowPainter({
    required this.pos,
    required this.grey,
    required this.color,
    required this.greyWidth,
    required this.gap,
  });
  final Offset pos;
  final bool grey;
  final Color color;
  final double greyWidth;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final rainbow = Rect.fromLTWH(
      0,
      0,
      size.width - greyWidth - gap,
      size.height,
    );
    final greyRect = Rect.fromLTWH(
      rainbow.right + gap,
      0,
      greyWidth,
      size.height,
    );
    // Regenbogen: Farbtöne waagrecht, oben weiß, Mitte rein, unten schwarz.
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(rainbow, const Radius.circular(12)),
    );
    canvas.drawRect(
      rainbow,
      Paint()
        ..shader = LinearGradient(
          colors: [
            for (var h = 0; h <= 360; h += 30)
              HSLColor.fromAHSL(
                1,
                h.toDouble().clamp(0, 359.9),
                1,
                0.5,
              ).toColor(),
          ],
        ).createShader(rainbow),
    );
    canvas.drawRect(
      rainbow,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white,
            Color(0x00FFFFFF),
            Color(0x00000000),
            Colors.black,
          ],
          stops: [0, 0.5, 0.5, 1],
        ).createShader(rainbow),
    );
    canvas.restore();
    // Graustufen
    canvas.drawRRect(
      RRect.fromRectAndRadius(greyRect, const Radius.circular(10)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Colors.black],
        ).createShader(greyRect),
    );
    // Markierung: Ring in der gewählten Farbe
    final r = grey ? greyRect : rainbow;
    final c = Offset(
      r.left + pos.dx * r.width,
      (pos.dy * size.height).clamp(0, size.height),
    );
    canvas.drawCircle(c, 11, Paint()..color = const Color(0x55000000));
    canvas.drawCircle(c, 10, Paint()..color = Colors.white);
    canvas.drawCircle(c, 7.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_RainbowPainter old) =>
      old.pos != pos || old.grey != grey || old.color != color;
}
