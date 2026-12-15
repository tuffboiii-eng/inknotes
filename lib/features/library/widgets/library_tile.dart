import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';
import '../../../data/providers.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../../models/enums.dart';
import '../library_items.dart';
import 'notebook_cover.dart';

/// Eine Karte im Bibliotheksraster: Cover bzw. Ordner, Titel, Datum und
/// ein kleiner Pfeil für das Kontextmenü.
///
/// * Tippen öffnet (oder wählt im Auswahlmodus aus)
/// * Langes Drücken hebt die Karte an – dann per Drag & Drop auf einen
///   Ordner (oder in der Seitenleiste) ablegen
/// * Ordner-Karten sind selbst Ablageziele
class LibraryTile extends ConsumerStatefulWidget {
  const LibraryTile({
    super.key,
    required this.item,
    required this.onTap,
    required this.onMenu,
    this.selectionMode = false,
    this.selected = false,
    this.dragPayload,
    this.onDropInto,
    this.subtitle,
  });

  final LibraryItem item;
  final VoidCallback onTap;
  final void Function(BuildContext anchor, Offset? position) onMenu;
  final bool selectionMode;
  final bool selected;

  /// Objekte, die beim Ziehen dieser Karte mitgenommen werden. `null` = nicht ziehbar.
  final List<ItemRef>? dragPayload;

  /// Wird aufgerufen, wenn Objekte auf diese (Ordner-)Karte fallen gelassen werden.
  final void Function(List<ItemRef> refs)? onDropInto;
  final String? subtitle;

  @override
  ConsumerState<LibraryTile> createState() => _LibraryTileState();
}

class _LibraryTileState extends ConsumerState<LibraryTile> {
  bool _pressed = false;
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final lib = ref.watch(libraryProvider).value;

    final subtitle =
        widget.subtitle ??
        switch (item) {
          FolderItem() => l.itemCount(lib?.itemCountIn(item.id) ?? 0),
          NotebookItem() => formatItemDate(item.updatedAt, l, locale),
        };

    Widget art(bool highlighted) => switch (item) {
      FolderItem(:final folder) => FolderArt(
        color: Color(folder.color),
        highlighted: highlighted,
      ),
      NotebookItem(:final notebook) => NotebookCover(
        pattern:
            CoverPattern.values[notebook.coverPattern.clamp(
              0,
              CoverPattern.values.length - 1,
            )],
        color: Color(notebook.coverColor),
        title: notebook.title,
      ),
    };

    Widget artWithBadges(bool highlighted) => Stack(
      clipBehavior: Clip.none,
      children: [
        art(highlighted),
        if (widget.selectionMode)
          Positioned(
            right: 6,
            bottom: 6,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.selected
                    ? context.accent
                    : Colors.white.withValues(alpha: 0.85),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [
                  BoxShadow(color: Color(0x33000000), blurRadius: 4),
                ],
              ),
              child: widget.selected
                  ? const Icon(
                      CupertinoIcons.checkmark_alt,
                      size: 16,
                      color: Colors.white,
                    )
                  : null,
            ),
          ),
      ],
    );

    Widget artArea = LayoutBuilder(
      builder: (context, c) {
        return DragTarget<List<ItemRef>>(
          onWillAcceptWithDetails: (d) {
            if (widget.onDropInto == null || item is! FolderItem) return false;
            final ok = !d.data.any(
              (r) =>
                  r.isFolder &&
                  (lib?.isSelfOrDescendant(item.id, r.id) ?? true),
            );
            if (ok) Haptics.selection();
            return ok;
          },
          onAcceptWithDetails: (d) => widget.onDropInto?.call(d.data),
          builder: (context, candidate, rejected) {
            final highlighted = candidate.isNotEmpty;
            return Align(
              alignment: Alignment.bottomCenter,
              child: AnimatedScale(
                scale: _pressed ? 0.96 : (_hovering ? 1.02 : 1),
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOut,
                child: artWithBadges(highlighted),
              ),
            );
          },
        );
      },
    );

    if (widget.dragPayload != null && !widget.selectionMode ||
        widget.dragPayload != null && widget.selected) {
      final payload = widget.dragPayload!;
      artArea = LongPressDraggable<List<ItemRef>>(
        data: payload,
        delay: const Duration(milliseconds: 380),
        hapticFeedbackOnStart: true,
        onDragStarted: Haptics.medium,
        feedback: _DragFeedback(art: art(false), count: payload.length),
        childWhenDragging: Opacity(opacity: 0.3, child: artArea),
        child: artArea,
      );
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        onTap: widget.onTap,
        onSecondaryTapUp: (d) => widget.onMenu(context, d.globalPosition),
        child: Column(
          children: [
            Expanded(child: artArea),
            const SizedBox(height: 10),
            Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: context.label,
              ),
            ),
            const SizedBox(height: 2),
            Builder(
              builder: (anchor) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.selectionMode
                      ? widget.onTap
                      : () => widget.onMenu(anchor, null),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 2,
                      horizontal: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (item.isFavorite) ...[
                          const Icon(
                            CupertinoIcons.star_fill,
                            size: 12,
                            color: Color(0xFFF5B400),
                          ),
                          const SizedBox(width: 3),
                        ],
                        Flexible(
                          child: Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: context.secondaryLabel,
                            ),
                          ),
                        ),
                        if (!widget.selectionMode) ...[
                          const SizedBox(width: 2),
                          Icon(
                            CupertinoIcons.chevron_down,
                            size: 12,
                            color: context.secondaryLabel,
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _DragFeedback extends StatelessWidget {
  const _DragFeedback({required this.art, required this.count});
  final Widget art;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Transform.rotate(
        angle: -0.04,
        child: SizedBox(
          width: 110,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Opacity(opacity: 0.92, child: art),
              if (count > 1)
                Positioned(
                  top: -8,
                  right: -8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.destructive,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$count',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Die „+ Neu“-Kachel am Anfang des Rasters.
class NewItemTile extends StatelessWidget {
  const NewItemTile({super.key, required this.label, required this.onTap});
  final String label;
  final void Function(BuildContext anchor) onTap;

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (anchor) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onTap(anchor),
          child: Column(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: AspectRatio(
                    aspectRatio: 0.77,
                    child: CustomPaint(
                      painter: _DashedBorderPainter(context.secondaryLabel),
                      child: Center(
                        child: Icon(
                          CupertinoIcons.plus,
                          size: 40,
                          color: context.accent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: context.accent,
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1),
      const Radius.circular(10),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 12) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color;
}
