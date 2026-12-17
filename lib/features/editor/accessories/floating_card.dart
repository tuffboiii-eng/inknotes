import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../toolbar/editor_theme.dart';

/// Schwebende, verschiebbare Karte für Zubehör (Zeitmesser, Aufnahme).
/// [position] ist die linke obere Ecke in Koordinaten der Arbeitsfläche.
class FloatingCard extends StatelessWidget {
  const FloatingCard({
    super.key,
    required this.title,
    required this.icon,
    required this.position,
    required this.onMove,
    required this.onClose,
    required this.child,
    this.width = 280,
    this.accent,
  });

  final String title;
  final IconData icon;
  final Offset position;
  final ValueChanged<Offset> onMove;
  final VoidCallback onClose;
  final Widget child;
  final double width;

  /// Farbe des Symbols (z. B. rot während einer Aufnahme).
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: position.dx,
      top: position.dy,
      width: width,
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          decoration: BoxDecoration(
            color: EditorColors.popover,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: EditorColors.hairline),
            boxShadow: const [
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 24,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (d) => onMove(position + d.delta),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 4, 4),
                  child: Row(
                    children: [
                      Icon(
                        icon,
                        size: 16,
                        color: accent ?? EditorColors.accent,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: EditorColors.text,
                          ),
                        ),
                      ),
                      const Icon(
                        LucideIcons.gripHorizontal,
                        size: 16,
                        color: EditorColors.textMuted,
                      ),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(34, 34),
                        onPressed: onClose,
                        child: const Icon(
                          LucideIcons.x,
                          size: 16,
                          color: EditorColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Runder Knopf in den Zubehör-Karten.
class CardButton extends StatelessWidget {
  const CardButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.label,
    this.filled = false,
    this.color,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? label;
  final bool filled;
  final Color? color;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final c = color ?? EditorColors.accent;
    final enabled = onTap != null;
    Widget b = GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 38,
        padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 14),
        width: label == null ? 38 : null,
        decoration: BoxDecoration(
          color: filled
              ? c.withValues(alpha: enabled ? 1 : 0.4)
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(19),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: filled
                  ? Colors.white
                  : (enabled ? EditorColors.text : EditorColors.textMuted),
            ),
            if (label != null) ...[
              const SizedBox(width: 6),
              Text(
                label!,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: filled ? Colors.white : EditorColors.text,
                ),
              ),
            ],
          ],
        ),
      ),
    );
    if (tooltip != null) b = Tooltip(message: tooltip!, child: b);
    return b;
  }
}
