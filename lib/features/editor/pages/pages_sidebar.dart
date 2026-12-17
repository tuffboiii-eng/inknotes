import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/haptics.dart';
import '../../../core/theme.dart';
import '../../../data/library_repository.dart';
import '../../../l10n/gen/app_localizations.dart';
import '../../../models/enums.dart';
import '../../library/widgets/new_notebook_sheet.dart';
import '../../library/widgets/popover_menu.dart';
import '../../paper/paper_painter.dart';
import '../canvas/page_view.dart';
import '../editor_controller.dart';
import '../elements/page_element.dart';

const kPagesSidebarWidth = 284.0;

/// Aktionen, die die Seitenleiste auslöst (umgesetzt im Editor).
class PageActions {
  const PageActions({
    required this.select,
    required this.insert,
    required this.duplicate,
    required this.delete,
    required this.changeTemplate,
    required this.sharePng,
    this.scan,
  });

  final void Function(int index) select;
  final void Function(int index) insert;
  final void Function(String pageId) duplicate;
  final void Function(String pageId) delete;
  final void Function(String pageId) changeTemplate;
  final void Function(String pageId, BuildContext anchor) sharePng;

  /// Dokument scannen und hinter der aktuellen Seite einfügen.
  final VoidCallback? scan;
}

/// Seitenleiste mit Vorschaubildern in zwei Spalten: antippen springt hin,
/// lange drücken und ziehen sortiert um, „⌄“ öffnet das Seitenmenü.
class PagesSidebar extends StatefulWidget {
  const PagesSidebar({
    super.key,
    required this.controller,
    required this.currentPage,
    required this.actions,
    required this.onClose,
  });

  final EditorController controller;
  final int currentPage;
  final PageActions actions;
  final VoidCallback onClose;

  @override
  State<PagesSidebar> createState() => _PagesSidebarState();
}

class _PagesSidebarState extends State<PagesSidebar> {
  final _scroll = ScrollController();
  static const _rowExtentGuess = 200.0;
  int? _dragging;
  int? _hoverTarget;

  @override
  void didUpdateWidget(PagesSidebar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentPage != widget.currentPage) {
      _reveal(widget.currentPage);
    }
  }

  /// Hält die aktuelle Seite in der Leiste sichtbar.
  void _reveal(int index) {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    final top = (index ~/ 2) * _rowExtentGuess;
    if (top < pos.pixels ||
        top + _rowExtentGuess > pos.pixels + pos.viewportDimension) {
      _scroll.animateTo(
        (top - pos.viewportDimension / 3).clamp(0, pos.maxScrollExtent),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _headerMenu(BuildContext anchor) {
    final l = AppLocalizations.of(anchor);
    showPopoverMenu(anchor, [
      MenuAction(
        label: l.insertPageAfter,
        icon: CupertinoIcons.add,
        onSelected: () => widget.actions.insert(widget.currentPage + 1),
      ),
      MenuAction(
        label: l.insertPageBefore,
        icon: CupertinoIcons.arrow_up_doc,
        onSelected: () => widget.actions.insert(widget.currentPage),
      ),
      if (widget.actions.scan != null)
        MenuAction(
          label: l.scanDocument,
          icon: LucideIcons.scanLine,
          onSelected: widget.actions.scan!,
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = widget.controller;
    final bg = context.isDark
        ? const Color(0xFF1C1C1E)
        : const Color(0xFFF2F2F6);
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final pages = c.pages;
        return Container(
          width: kPagesSidebarWidth,
          decoration: BoxDecoration(
            color: bg,
            border: Border(
              right: BorderSide(color: context.separator, width: 0.5),
            ),
          ),
          child: Column(
            children: [
              SizedBox(
                height: 48,
                child: Row(
                  children: [
                    const SizedBox(width: 6),
                    Builder(
                      builder: (anchor) => CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(36, 36),
                        onPressed: () => _headerMenu(anchor),
                        child: const Icon(
                          CupertinoIcons.ellipsis_circle,
                          size: 22,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        '${l.pages}  ·  ${pages.length}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Tooltip(
                      message: l.close,
                      child: CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(36, 36),
                        onPressed: widget.onClose,
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: context.secondaryLabel.withValues(
                              alpha: 0.16,
                            ),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            CupertinoIcons.xmark,
                            size: 13,
                            color: context.secondaryLabel,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    const pad = 14.0;
                    const gap = 12.0;
                    final tileW = (box.maxWidth - pad * 2 - gap) / 2;
                    return SingleChildScrollView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(pad, 6, pad, 28),
                      child: Wrap(
                        spacing: gap,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < pages.length; i++)
                            _dragTile(c, pages, i, tileW),
                          _AddPageTile(
                            width: tileW,
                            aspect: pages.isEmpty
                                ? 1.414
                                : pages.last.height / pages.last.width,
                            tooltip: l.addPage,
                            onTap: () => widget.actions.insert(pages.length),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _dragTile(EditorController c, List<PageMeta> pages, int i, double w) {
    final meta = pages[i];
    final tile = _PageThumbTile(
      controller: c,
      meta: meta,
      index: i,
      width: w,
      selected: i == widget.currentPage,
      actions: widget.actions,
      canDelete: pages.length > 1,
    );
    return DragTarget<int>(
      key: ValueKey(meta.id),
      onWillAcceptWithDetails: (d) {
        if (d.data == i) return false;
        if (_hoverTarget != i) setState(() => _hoverTarget = i);
        return true;
      },
      onLeave: (_) {
        if (_hoverTarget == i) setState(() => _hoverTarget = null);
      },
      onAcceptWithDetails: (d) {
        final from = d.data;
        setState(() => _hoverTarget = null);
        Haptics.light();
        c.reorder(from, i).then((_) => widget.actions.select(i));
      },
      builder: (context, candidates, _) {
        final hovering = _hoverTarget == i && candidates.isNotEmpty;
        return LongPressDraggable<int>(
          data: i,
          delay: const Duration(milliseconds: 280),
          hapticFeedbackOnStart: true,
          onDragStarted: () => setState(() => _dragging = i),
          onDragEnd: (_) => setState(() {
            _dragging = null;
            _hoverTarget = null;
          }),
          feedback: Transform.scale(
            scale: 1.06,
            child: Material(
              color: Colors.transparent,
              elevation: 10,
              shadowColor: Colors.black45,
              child: SizedBox(
                width: w,
                height: w * meta.height / meta.width,
                child: PageThumbnail(controller: c, meta: meta),
              ),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.3, child: tile),
          child: AnimatedSlide(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            offset: hovering && _dragging != null
                ? Offset(_dragging! < i ? -0.06 : 0.06, 0)
                : Offset.zero,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 150),
              opacity: hovering ? 0.7 : 1,
              child: tile,
            ),
          ),
        );
      },
    );
  }
}

class _AddPageTile extends StatelessWidget {
  const _AddPageTile({
    required this.width,
    required this.aspect,
    required this.tooltip,
    required this.onTap,
  });
  final double width;
  final double aspect;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final h = (width * aspect).clamp(70.0, 220.0);
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: () {
          Haptics.light();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: CustomPaint(
            painter: _DashedBorderPainter(
              color: context.secondaryLabel.withValues(alpha: 0.5),
            ),
            child: SizedBox(
              width: width,
              height: h,
              child: Icon(
                CupertinoIcons.add,
                size: 30,
                color: context.secondaryLabel,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(1),
          const Radius.circular(8),
        ),
      );
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 7), paint);
        d += 12;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color;
}

class _PageThumbTile extends StatelessWidget {
  const _PageThumbTile({
    required this.controller,
    required this.meta,
    required this.index,
    required this.width,
    required this.selected,
    required this.actions,
    required this.canDelete,
  });

  final EditorController controller;
  final PageMeta meta;
  final int index;
  final double width;
  final bool selected;
  final PageActions actions;
  final bool canDelete;

  bool get _isCover =>
      !meta.isPdf &&
      meta.template >= 0 &&
      meta.template < PaperTemplate.values.length &&
      PaperTemplate.values[meta.template].isCover;

  void _menu(BuildContext anchor) {
    final l = AppLocalizations.of(anchor);
    showPopoverMenu(anchor, [
      MenuAction(
        label: l.insertPageBefore,
        icon: CupertinoIcons.arrow_up_doc,
        onSelected: () => actions.insert(index),
      ),
      MenuAction(
        label: l.insertPageAfter,
        icon: CupertinoIcons.add,
        onSelected: () => actions.insert(index + 1),
      ),
      MenuAction(
        label: l.duplicatePage,
        icon: CupertinoIcons.doc_on_doc,
        onSelected: () => actions.duplicate(meta.id),
      ),
      if (!meta.isPdf && !_isCover)
        MenuAction(
          label: l.changeTemplate,
          icon: CupertinoIcons.square_grid_2x2,
          onSelected: () => actions.changeTemplate(meta.id),
        ),
      MenuAction(
        label: l.sharePagePng,
        icon: CupertinoIcons.square_arrow_up,
        onSelected: () => actions.sharePng(meta.id, anchor),
      ),
      if (canDelete)
        MenuAction(
          label: l.deletePage,
          icon: CupertinoIcons.trash,
          destructive: true,
          dividerBefore: true,
          onSelected: () => actions.delete(meta.id),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    controller.ensureLoaded(meta.id);
    final thumbW = width - 10;
    final thumbH = (thumbW * meta.height / meta.width).clamp(60.0, 220.0);
    final accent = context.accent;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Haptics.selection();
        actions.select(index);
      },
      onSecondaryTapUp: (_) => _menu(context),
      child: SizedBox(
        width: width,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selected ? accent : Colors.transparent,
                  width: 2.5,
                ),
              ),
              child: Container(
                width: thumbW,
                height: thumbH,
                decoration: const BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x22000000),
                      blurRadius: 5,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                child: PageThumbnail(controller: controller, meta: meta),
              ),
            ),
            Builder(
              builder: (ctx) => CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(40, 30),
                onPressed: () => _menu(ctx),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 200),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: selected ? accent : context.secondaryLabel,
                      ),
                      child: Text('${index + 1}'),
                    ),
                    if (meta.bookmarked) ...[
                      const SizedBox(width: 4),
                      const Icon(
                        LucideIcons.bookmark,
                        size: 12,
                        color: Color(0xFF4CC3BA),
                      ),
                    ],
                    const SizedBox(width: 3),
                    Icon(
                      CupertinoIcons.chevron_down,
                      size: 11,
                      color: selected ? accent : context.secondaryLabel,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Verkleinerte Seite: Papier bzw. PDF plus Tinte.
class PageThumbnail extends StatelessWidget {
  const PageThumbnail({
    super.key,
    required this.controller,
    required this.meta,
  });
  final EditorController controller;
  final PageMeta meta;

  @override
  Widget build(BuildContext context) {
    final template = PaperTemplate
        .values[meta.template.clamp(0, PaperTemplate.values.length - 1)];
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (meta.isPdf)
            PdfPageImage(
              cache: controller.pdfCache,
              pdfId: meta.pdfId!,
              pageIndex: meta.pdfPageIndex!,
              bucket: 1,
            )
          else
            CustomPaint(
              painter: PaperPainter(
                template: template,
                pageSize: Size(meta.width, meta.height),
                paperColor: Color(meta.paperColor),
                labels: plannerLabels(context),
                cover: controller.cover,
              ),
            ),
          CustomPaint(
            painter: _ThumbInkPainter(controller.ink(meta.id), controller),
          ),
        ],
      ),
    );
  }
}

class _ThumbInkPainter extends CustomPainter {
  _ThumbInkPainter(this.ink, this.c)
    : super(repaint: Listenable.merge([ink, c.images]));
  final PageInk ink;
  final EditorController c;

  @override
  void paint(Canvas canvas, Size size) {
    if (ink.strokes.isEmpty && ink.elements.isEmpty) return;
    canvas.scale(size.width / ink.meta.width);
    paintElements(canvas, ink.elements, c.image);
    if (ink.strokes.isNotEmpty) canvas.drawPicture(ink.fullPicture);
  }

  @override
  bool shouldRepaint(_ThumbInkPainter old) => old.ink != ink || old.c != c;
}
