import 'package:material_ui/material_ui.dart';

/// Responsives Raster für Cover-Karten. Die Spaltenzahl richtet sich nach
/// der verfügbaren Breite – funktioniert so auch in Split View / Slide Over.
class LibraryGrid extends StatelessWidget {
  const LibraryGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.leading,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// Optionale erste Kachel (z. B. „+ Neu“).
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final horizontalPadding = width > 700 ? 32.0 : 18.0;
        final available = width - horizontalPadding * 2;
        final target = width > 700 ? 180.0 : 150.0;
        const spacing = 22.0;
        final columns = ((available + spacing) / (target + spacing))
            .floor()
            .clamp(2, 10);
        final tileWidth = (available - spacing * (columns - 1)) / columns;
        final extent = tileWidth / 0.77 + 56;
        final offset = leading == null ? 0 : 1;

        return SliverPadding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            16,
            horizontalPadding,
            0,
          ),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisExtent: extent,
              crossAxisSpacing: spacing,
              mainAxisSpacing: 26,
            ),
            delegate: SliverChildBuilderDelegate((context, i) {
              if (leading != null && i == 0) return leading!;
              return itemBuilder(context, i - offset);
            }, childCount: itemCount + offset),
          ),
        );
      },
    );
  }
}
