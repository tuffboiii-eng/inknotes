import 'package:cupertino_ui/cupertino_ui.dart';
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

const kPagesSidebarWidth = 188.0;

/// Aktionen, die die Seitenleiste auslöst (umgesetzt im Editor).
class PageActions {
  const PageActions({
    required this.select,
    required this.insert,
    required this.duplicate,
    required this.delete,
    required this.changeTemplate,
    required this.sharePng,
  });

  final void Function(int index) select;
  final void Function(int index) insert;
  final void Function(String pageId) duplicate;
  final void Function(String pageId) delete;
  final void Function(String pageId) changeTemplate;
  final void Function(String pageId, BuildContext anchor) sharePng;
}

/// Seitenleiste mit Vorschaubildern: antippen springt hin, lange drücken und
/// ziehen sortiert um, „⋯“ öffnet das Seitenmenü.
class PagesSidebar extends StatefulWidget {
  const PagesSidebar({
    super.key,
    required this.controller,
    required this.currentPage,
    required this.actions,
  });

  final EditorController controller;
  final int currentPage;
  final PageActions actions;

  @override
  State<PagesSidebar> createState() => _PagesSidebarState();
}

class _PagesSidebarState extends State<PagesSidebar> {
  final _scroll = ScrollController();
  static const _itemExtentGuess = 196.0;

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
    final top = index * _itemExtentGuess;
    if (top < pos.pixels ||
        top + _itemExtentGuess > pos.pixels + pos.viewportDimension) {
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

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = widget.controller;
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final pages = c.pages;
        return Container(
          width: kPagesSidebarWidth,
          decoration: BoxDecoration(
            color: context.isDark
                ? const Color(0xFF1C1C1E)
                : const Color(0xFFF4F4F7),
            border: Border(
              right: BorderSide(color: context.separator, width: 0.5),
            ),
          ),
          child: Column(
            children: [
              SizedBox(
                height: 44,
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    Text(
                      l.pages,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${pages.length}',
                      style: TextStyle(
                        fontSize: 13,
                        color: context.secondaryLabel,
                      ),
                    ),
                    const Spacer(),
                    Tooltip(
                      message: l.addPage,
                      child: CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        minimumSize: const Size(36, 36),
                        onPressed: () =>
                            widget.actions.insert(widget.currentPage + 1),
                        child: const Icon(CupertinoIcons.add, size: 20),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ReorderableListView.builder(
                  scrollController: _scroll,
                  padding: const EdgeInsets.fromLTRB(0, 4, 0, 24),
                  itemCount: pages.length,
                  buildDefaultDragHandles: false,
                  proxyDecorator: (child, index, anim) => AnimatedBuilder(
                    animation: anim,
                    builder: (context, child) => Transform.scale(
                      scale: 1 + 0.06 * Curves.easeOut.transform(anim.value),
                      child: Material(
                        color: Colors.transparent,
                        elevation: 8 * anim.value,
                        shadowColor: Colors.black38,
                        child: child,
                      ),
                    ),
                    child: child,
                  ),
                  onReorderStart: (_) => Haptics.medium(),
                  onReorderItem: (from, to) {
                    if (from == to) return;
                    Haptics.light();
                    c.reorder(from, to).then((_) => widget.actions.select(to));
                  },
                  itemBuilder: (context, i) {
                    final meta = pages[i];
                    return ReorderableDelayedDragStartListener(
                      key: ValueKey(meta.id),
                      index: i,
                      child: _PageThumbTile(
                        controller: c,
                        meta: meta,
                        index: i,
                        selected: i == widget.currentPage,
                        actions: widget.actions,
                        canDelete: pages.length > 1,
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
}

class _PageThumbTile extends StatelessWidget {
  const _PageThumbTile({
    required this.controller,
    required this.meta,
    required this.index,
    required this.selected,
    required this.actions,
    required this.canDelete,
  });

  final EditorController controller;
  final PageMeta meta;
  final int index;
  final bool selected;
  final PageActions actions;
  final bool canDelete;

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
      if (!meta.isPdf)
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
    const thumbW = 116.0;
    final thumbH = (thumbW * meta.height / meta.width).clamp(60.0, 170.0);
    final accent = context.accent;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Haptics.selection();
        actions.select(index);
      },
      onSecondaryTapUp: (_) => _menu(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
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
            const SizedBox(height: 4),
            SizedBox(
              height: 26,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 200),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? accent : context.secondaryLabel,
                    ),
                    child: Text('${index + 1}'),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOut,
                    child: selected
                        ? Builder(
                            builder: (ctx) => CupertinoButton(
                              padding: const EdgeInsets.only(left: 6),
                              minimumSize: const Size(26, 26),
                              onPressed: () => _menu(ctx),
                              child: Icon(
                                CupertinoIcons.ellipsis_circle,
                                size: 18,
                                color: accent,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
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
              ),
            ),
          CustomPaint(painter: _ThumbInkPainter(controller.ink(meta.id))),
        ],
      ),
    );
  }
}

class _ThumbInkPainter extends CustomPainter {
  _ThumbInkPainter(this.ink) : super(repaint: ink);
  final PageInk ink;

  @override
  void paint(Canvas canvas, Size size) {
    if (ink.strokes.isEmpty) return;
    canvas.scale(size.width / ink.meta.width);
    canvas.drawPicture(ink.picture);
  }

  @override
  bool shouldRepaint(_ThumbInkPainter old) => old.ink != ink;
}
