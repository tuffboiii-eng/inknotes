import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';

/// Zeigt ein kleines schwebendes Panel unter dem Widget von [anchor]
/// (wie ein iPadOS-Popover).
Future<T?> showAnchoredPanel<T>(
  BuildContext anchor, {
  required WidgetBuilder builder,
  double width = 300,
}) {
  Haptics.light();
  final overlay =
      Navigator.of(
            anchor,
            rootNavigator: true,
          ).overlay!.context.findRenderObject()!
          as RenderBox;
  final box = anchor.findRenderObject()! as RenderBox;
  final rect = box.localToGlobal(Offset.zero, ancestor: overlay) & box.size;
  final screen = overlay.size;
  final w = width.clamp(200.0, screen.width - 16);
  final left = (rect.center.dx - w / 2).clamp(8.0, screen.width - w - 8);
  final top = rect.bottom + 8;

  return showGeneralDialog<T>(
    context: anchor,
    barrierDismissible: true,
    barrierLabel: 'panel',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 180),
    transitionBuilder: (ctx, a, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
      child: ScaleTransition(
        alignment: Alignment.topCenter,
        scale: Tween(
          begin: 0.92,
          end: 1.0,
        ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ),
    pageBuilder: (ctx, _, _) => Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          width: w,
          child: PanelSurface(child: builder(ctx)),
        ),
      ],
    ),
  );
}

class PanelSurface extends StatelessWidget {
  const PanelSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.isDark ? const Color(0xFF2C2C2E) : Colors.white,
      elevation: 0,
      borderRadius: BorderRadius.circular(16),
      shadowColor: Colors.black,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: ColoredBox(
            color: context.isDark ? const Color(0xFF2C2C2E) : Colors.white,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Farbraster für die Farbauswahl.
class ColorGrid extends StatelessWidget {
  const ColorGrid({
    super.key,
    required this.colors,
    required this.selected,
    required this.onPick,
  });

  final List<int> colors;
  final int? selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final c in colors)
          GestureDetector(
            onTap: () {
              Haptics.selection();
              onPick(c);
            },
            child: ColorDot(color: Color(c), selected: c == selected, size: 34),
          ),
      ],
    );
  }
}

class ColorDot extends StatelessWidget {
  const ColorDot({
    super.key,
    required this.color,
    required this.selected,
    this.size = 26,
  });
  final Color color;
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ring = context.accent;
    final light = color.computeLuminance() > 0.85;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: size,
      height: size,
      padding: EdgeInsets.all(selected ? 3 : 0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? ring : Colors.transparent,
          width: 2,
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: light ? Border.all(color: const Color(0x33000000)) : null,
        ),
      ),
    );
  }
}

/// Slider-Panel zum Feineinstellen einer Strichstärke.
class WidthSliderPanel extends StatefulWidget {
  const WidthSliderPanel({
    super.key,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String title;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  State<WidthSliderPanel> createState() => _WidthSliderPanelState();
}

class _WidthSliderPanelState extends State<WidthSliderPanel> {
  late double _v = widget.value.clamp(widget.min, widget.max);

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              widget.title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            Text(
              _v.toStringAsFixed(1),
              style: TextStyle(color: context.secondaryLabel, fontSize: 15),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: CupertinoSlider(
            value: _v,
            min: widget.min,
            max: widget.max,
            activeColor: context.accent,
            onChanged: (v) {
              setState(() => _v = v);
              widget.onChanged(v);
            },
          ),
        ),
      ],
    );
  }
}
