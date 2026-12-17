import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/appearance.dart';
import '../../../core/haptics.dart';

/// Gestaltung des Editors: dunkle Arbeitsfläche, nachtblaue Navigation,
/// anthrazitfarbene Werkzeugleiste, gedecktes Türkis für die Auswahl und
/// warmweißes Papier. Eigene Farbwerte (keine fremden Markenfarben).
abstract final class EditorColors {
  /// Vom Nutzer gewählte Farben (Einstellungen → Anpassen).
  static Appearance _a = const Appearance();
  static void apply(Appearance a) => _a = a;

  // Kopfleiste (Standard: dunkles Aubergine – eigene Farbe, kein Marken-Blau).
  static Color get nav => Color(_a.header);
  static Color get tabStrip => Color.lerp(nav, Colors.black, 0.38)!;
  static Color get toolbar => Color(_a.subBar);
  static Color get workspace => Color(_a.workspace);
  static Color get popover => Color.lerp(toolbar, Colors.white, 0.04)!;
  static Color get popoverRaised => Color.lerp(toolbar, Colors.white, 0.09)!;
  static const hairline = Color(0x1FFFFFFF);
  static Color get accent => Color(_a.accent);
  static Color get accentSoft => accent.withValues(alpha: 0.2);
  static const icon = Color(0xEBFFFFFF);
  static const iconMuted = Color(0x8CFFFFFF);
  static const text = Color(0xF2FFFFFF);
  static const textMuted = Color(0x99FFFFFF);
  static const danger = Color(0xFFFF6B5E);

  /// Kräftige Akzentfarbe für Symbole auf heller Auswahl.
  static Color get accentDeep {
    final hsl = HSLColor.fromColor(accent);
    return hsl.withLightness(hsl.lightness.clamp(0.0, 0.36)).toColor();
  }

  /// Hintergrund eines ausgewählten Werkzeugs (hell, Symbol farbig).
  static const selectedLight = Color(0xF2FFFFFF);

  /// Papierfarbe für neue Notizen.
  static int get paper => _a.paper;
}

/// Wartezeit, bis beim Darüberfahren (Maus, Pencil mit Schwebe-Erkennung)
/// der Name eines Knopfs erscheint.
const kTooltipWait = Duration(milliseconds: 300);

/// Maße der Leisten.
abstract final class EditorMetrics {
  static const navHeight = 48.0;
  static const toolbarHeight = 50.0;
  static const iconSize = 21.0;
  static const buttonSize = 40.0;
  static const radius = 14.0;
}

/// Runder Knopf in den Leisten: Lucide-Symbol, gedrückt leicht verkleinert,
/// ausgewählt mit türkisem Hintergrund.
class BarButton extends StatefulWidget {
  const BarButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.selected = false,
    this.active = false,
    this.size = EditorMetrics.buttonSize,
    this.iconSize = EditorMetrics.iconSize,
    this.color,
    this.badge,
    this.selectedIconColor,
    this.glyph,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  /// Ausgewähltes Werkzeug (türkis hinterlegt).
  final bool selected;

  /// Eingeschaltet (z. B. Seitenleiste offen): dezent hinterlegt.
  final bool active;
  final double size;
  final double iconSize;
  final Color? color;

  /// Kleiner Punkt in der Werkzeugfarbe (z. B. aktuelle Stiftfarbe).
  final Color? badge;

  /// Ausgewählt: heller Grund und farbiges Symbol in dieser Farbe (statt
  /// weißem Symbol auf Türkis).
  final Color? selectedIconColor;

  /// Eigenes Symbol statt [icon] (übernimmt Farbe und Größe des Symbols).
  final Widget? glyph;

  @override
  State<BarButton> createState() => _BarButtonState();
}

class _BarButtonState extends State<BarButton>
    with SingleTickerProviderStateMixin {
  bool _down = false;
  bool _hover = false;

  /// Kurzes „Hüpfen“ des Symbols, wenn das Werkzeug ausgewählt wird.
  late final _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );

  @override
  void didUpdateWidget(BarButton old) {
    super.didUpdateWidget(old);
    if (widget.selected && !old.selected) _pop.forward(from: 0);
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final fg = !enabled
        ? EditorColors.iconMuted.withValues(alpha: 0.3)
        : widget.selected
        ? (widget.selectedIconColor ?? Colors.white)
        : (widget.color ?? EditorColors.icon);
    final bg = widget.selected
        ? (widget.selectedIconColor != null
              ? EditorColors.selectedLight
              : EditorColors.accent.withValues(alpha: 0.9))
        : widget.active
        ? Colors.white.withValues(alpha: 0.14)
        : Colors.white.withValues(alpha: _down ? 0.14 : (_hover ? 0.07 : 0));
    return Tooltip(
      message: widget.tooltip,
      waitDuration: kTooltipWait,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: enabled
              ? () {
                  Haptics.selection();
                  widget.onTap!();
                }
              : null,
          child: SizedBox(
            width: widget.size + 4,
            height: widget.size + 4,
            child: Center(
              child: AnimatedScale(
                duration: const Duration(milliseconds: 110),
                scale: _down ? 0.9 : 1,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      AnimatedBuilder(
                        animation: _pop,
                        builder: (context, child) {
                          final t = _pop.value;
                          // hoch, leicht gedreht, dann federnd zurück
                          final k = math.sin(t * math.pi) * (1 - t * 0.4);
                          return Transform.rotate(
                            angle: -0.12 * k,
                            child: Transform.scale(
                              scale: 1 + 0.18 * k,
                              child: child,
                            ),
                          );
                        },
                        child: widget.glyph != null
                            ? IconTheme(
                                data: IconThemeData(
                                  color: fg,
                                  size: widget.iconSize + 2,
                                ),
                                child: widget.glyph!,
                              )
                            : Icon(
                                widget.icon,
                                size: widget.iconSize,
                                color: fg,
                              ),
                      ),
                      if (widget.badge != null)
                        Positioned(
                          bottom: 5,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 14,
                            height: 3,
                            decoration: BoxDecoration(
                              color: widget.badge,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dunkle, abgerundete Fläche für Popover.
class PopoverSurface extends StatelessWidget {
  const PopoverSurface({
    super.key,
    required this.child,
    this.width = 320,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 16),
  });

  final Widget child;
  final double? width;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Container(
        width: width,
        decoration: BoxDecoration(
          color: EditorColors.popover,
          borderRadius: BorderRadius.circular(EditorMetrics.radius),
          border: Border.all(color: EditorColors.hairline),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 30,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(EditorMetrics.radius),
          child: DefaultTextStyle(
            style: const TextStyle(
              color: EditorColors.text,
              fontSize: 14,
              decoration: TextDecoration.none,
            ),
            child: IconTheme(
              data: const IconThemeData(color: EditorColors.icon, size: 18),
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Abschnittstitel in Popovern.
class PopoverLabel extends StatelessWidget {
  const PopoverLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text.toUpperCase(),
              style: const TextStyle(
                fontSize: 11.5,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w600,
                color: EditorColors.textMuted,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Segment-Auswahl im dunklen Stil (mit gleitender Markierung).
class DarkSegmented<T> extends StatelessWidget {
  const DarkSegmented({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.iconBuilder,
  });

  final T value;
  final List<(T, IconData?, String)> items;
  final ValueChanged<T> onChanged;

  /// Eigenes Symbol je Eintrag (z. B. gezeichnete Stifte) statt IconData.
  final Widget Function(T value, Color color)? iconBuilder;

  @override
  Widget build(BuildContext context) {
    final index = items.indexWhere((e) => e.$1 == value);
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth / items.length;
        return Container(
          height: 54,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                left: index < 0 ? -w : index * w + 3,
                top: 3,
                width: w - 6,
                height: 48,
                child: Container(
                  decoration: BoxDecoration(
                    color: EditorColors.popoverRaised,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                      color: EditorColors.accent.withValues(alpha: 0.7),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (v, icon, label) in items)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          Haptics.selection();
                          onChanged(v);
                        },
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (iconBuilder != null)
                              iconBuilder!(
                                v,
                                v == value
                                    ? EditorColors.accent
                                    : EditorColors.icon,
                              )
                            else if (icon != null)
                              Icon(
                                icon,
                                size: 19,
                                color: v == value
                                    ? EditorColors.accent
                                    : EditorColors.icon,
                              ),
                            const SizedBox(height: 3),
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: v == value
                                    ? EditorColors.text
                                    : EditorColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Schieberegler im dunklen Stil mit Wertanzeige.
class DarkSlider extends StatelessWidget {
  const DarkSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.label,
    this.onChangeEnd,
  });

  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: SliderTheme(
            data: SliderThemeData(
              trackHeight: 6,
              activeTrackColor: EditorColors.accent,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.14),
              thumbColor: Colors.white,
              overlayColor: EditorColors.accent.withValues(alpha: 0.2),
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: 11,
                elevation: 3,
              ),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 22),
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              onChanged: onChanged,
              onChangeEnd: onChangeEnd,
            ),
          ),
        ),
        if (label != null)
          SizedBox(
            width: 52,
            child: Text(
              label!,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13,
                color: EditorColors.textMuted,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
      ],
    );
  }
}

/// Zeile mit Beschriftung und Schalter.
class DarkSwitchRow extends StatelessWidget {
  const DarkSwitchRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.icon,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 17, color: EditorColors.iconMuted),
            const SizedBox(width: 10),
          ],
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
          Transform.scale(
            scale: 0.8,
            child: CupertinoSwitch(
              value: value,
              activeTrackColor: EditorColors.accent,
              onChanged: (v) {
                Haptics.selection();
                onChanged(v);
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Kleiner quadratischer Umschalt-Knopf (z. B. Fett/Kursiv).
class ToggleChip extends StatelessWidget {
  const ToggleChip({
    super.key,
    required this.selected,
    required this.onTap,
    required this.child,
    this.tooltip,
    this.width = 40,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final String? tooltip;
  final double width;

  @override
  Widget build(BuildContext context) {
    final w = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Haptics.selection();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: width,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? EditorColors.accent.withValues(alpha: 0.85)
              : Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(9),
        ),
        child: IconTheme(
          data: IconThemeData(
            size: 17,
            color: selected ? Colors.white : EditorColors.icon,
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(
              color: selected ? Colors.white : EditorColors.icon,
              fontSize: 15,
            ),
            child: child,
          ),
        ),
      ),
    );
    return tooltip == null ? w : Tooltip(message: tooltip!, child: w);
  }
}
