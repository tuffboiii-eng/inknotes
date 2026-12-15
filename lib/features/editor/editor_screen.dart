import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../models/enums.dart';
import '../library/widgets/new_notebook_sheet.dart';
import '../library/widgets/popover_menu.dart';
import '../paper/paper_painter.dart';
import '../pdf/pdf_import.dart';
import '../pdf/pdf_service.dart';
import '../search/notebook_search_panel.dart';
import '../search/search_widgets.dart';
import 'canvas/editor_canvas.dart';
import 'editor_controller.dart';
import 'open_tabs.dart';
import 'pages/pages_sidebar.dart';
import 'pages/template_sheet.dart';
import 'tool_settings.dart';
import 'toolbar/editor_toolbar.dart';

final _notebookProvider = StreamProvider.autoDispose.family<Notebook?, String>(
  (ref, id) => ref.watch(repositoryProvider).watchNotebook(id),
);

const _barCurve = Curves.easeOutCubic;
const _barDuration = Duration(milliseconds: 280);

/// Editor mit Tabs: oben die geöffneten Notizbücher, darunter Werkzeuge,
/// Seitenleiste und Zeichenfläche des aktiven Notizbuchs.
class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key});

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> {
  bool _collapsed = false;
  bool _sidebarOpen = false;
  bool _popping = false;

  @override
  void initState() {
    super.initState();
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    // Auf großen Bildschirmen (iPad quer) ist die Seitenleiste anfangs offen.
    _sidebarOpen = view.physicalSize.width / view.devicePixelRatio >= 1000;
  }

  void _toLibrary() {
    if (_popping) return;
    _popping = true;
    Haptics.light();
    Navigator.of(context).pop();
  }

  void _closeTab(String id) {
    Haptics.light();
    final next = ref.read(openTabsProvider.notifier).close(id);
    if (next == null) _toLibrary();
  }

  void _tabMenu(BuildContext anchor, String id) {
    final l = AppLocalizations.of(context);
    showPopoverMenu(anchor, [
      MenuAction(
        label: l.rename,
        icon: CupertinoIcons.pencil,
        onSelected: () async {
          final lib = ref.read(libraryProvider).value;
          final current =
              lib?.notebooks
                  .where((n) => n.id == id)
                  .map((n) => n.title)
                  .firstOrNull ??
              '';
          final name = await showTextInputDialog(
            context,
            title: l.rename,
            initial: current,
            confirmLabel: l.save,
            cancelLabel: l.cancel,
          );
          if (name == null) return;
          await ref.read(repositoryProvider).renameNotebook(id, name);
        },
      ),
      MenuAction(
        label: l.library,
        icon: CupertinoIcons.house,
        onSelected: _toLibrary,
      ),
      MenuAction(
        label: l.closeTab,
        icon: CupertinoIcons.xmark,
        dividerBefore: true,
        onSelected: () => _closeTab(id),
      ),
    ]);
  }

  void _toggleCollapsed() {
    Haptics.light();
    setState(() => _collapsed = !_collapsed);
  }

  @override
  Widget build(BuildContext context) {
    final tabs = ref.watch(openTabsProvider);
    final active = tabs.active;
    final topPad = MediaQuery.paddingOf(context).top;
    final tabBg = context.chromeNavy;

    if (active == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _toLibrary();
      });
    }

    return Scaffold(
      backgroundColor: context.isDark
          ? const Color(0xFF111113)
          : const Color(0xFFE6E7EB),
      body: Column(
        children: [
          AnimatedContainer(
            duration: _barDuration,
            height: topPad,
            color: _collapsed ? Colors.transparent : tabBg,
          ),
          _Collapsible(
            collapsed: _collapsed,
            child: EditorTabBar(
              onLibrary: _toLibrary,
              onSelect: (id) {
                Haptics.selection();
                ref.read(openTabsProvider.notifier).activate(id);
              },
              onClose: _closeTab,
              onTabMenu: _tabMenu,
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOut,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.012),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              ),
              child: active == null
                  ? const SizedBox.expand()
                  : _Workspace(
                      key: ValueKey(active),
                      notebookId: active,
                      collapsed: _collapsed,
                      sidebarOpen: _sidebarOpen,
                      onToggleSidebar: () {
                        Haptics.light();
                        setState(() => _sidebarOpen = !_sidebarOpen);
                      },
                      onToggleCollapsed: _toggleCollapsed,
                      onNotebookGone: () => _closeTab(active),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Klappt eine Leiste weich nach oben weg.
class _Collapsible extends StatelessWidget {
  const _Collapsible({required this.collapsed, required this.child});
  final bool collapsed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: AnimatedAlign(
        duration: _barDuration,
        curve: _barCurve,
        alignment: Alignment.bottomCenter,
        heightFactor: collapsed ? 0 : 1,
        child: AnimatedOpacity(
          duration: _barDuration,
          opacity: collapsed ? 0 : 1,
          child: child,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _Workspace extends ConsumerStatefulWidget {
  const _Workspace({
    super.key,
    required this.notebookId,
    required this.collapsed,
    required this.sidebarOpen,
    required this.onToggleSidebar,
    required this.onToggleCollapsed,
    required this.onNotebookGone,
  });

  final String notebookId;
  final bool collapsed;
  final bool sidebarOpen;
  final VoidCallback onToggleSidebar;
  final VoidCallback onToggleCollapsed;
  final VoidCallback onNotebookGone;

  @override
  ConsumerState<_Workspace> createState() => _WorkspaceState();
}

class _WorkspaceState extends ConsumerState<_Workspace>
    with WidgetsBindingObserver {
  late final EditorController _controller = EditorController(
    notebookId: widget.notebookId,
    repo: ref.read(repositoryProvider),
  );
  final _canvasKey = GlobalKey<EditorCanvasState>();
  int _currentPage = 0;
  bool _goneReported = false;

  /// Offene Suche (null = geschlossen); ändert sich der Schlüssel, startet
  /// das Suchfeld neu (z. B. bei einem Auftrag aus der Bibliothek).
  SearchRequest? _search;
  int _searchKey = 0;
  String _title = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_onChanged);
    ref.read(repositoryProvider).markNotebookOpened(widget.notebookId);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onChanged);
    _controller.dispose(); // speichert ausstehende Änderungen
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {});
    if (ref.read(searchRequestProvider) != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _checkSearchRequest();
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _controller.flush();
  }

  // ----------------------------------------------------------- Aktionen

  Future<void> _rename(String current) async {
    final l = AppLocalizations.of(context);
    final name = await showTextInputDialog(
      context,
      title: l.rename,
      initial: current,
      confirmLabel: l.save,
      cancelLabel: l.cancel,
    );
    if (name == null) return;
    await ref.read(repositoryProvider).renameNotebook(widget.notebookId, name);
  }

  /// Wartet, bis eine neue Seite im Stream angekommen ist, und springt hin.
  Future<void> _jumpToPageId(String id) async {
    for (var i = 0; i < 40; i++) {
      final idx = _controller.pages.indexWhere((p) => p.id == id);
      if (idx >= 0) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _canvasKey.currentState?.scrollToPage(idx),
        );
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
  }

  void _selectPage(int index) => _canvasKey.currentState?.scrollToPage(index);

  // ------------------------------------------------------------- Suche

  void _openSearch([SearchRequest? request]) {
    Haptics.light();
    _controller.clearSelection();
    if (_controller.editing != null) _controller.endText();
    setState(() {
      _search = request ?? SearchRequest(widget.notebookId, '');
      _searchKey++;
    });
  }

  void _closeSearch() {
    _controller.searchHighlights.value = const SearchHighlights();
    setState(() => _search = null);
  }

  void _revealHit(String pageId, Rect rect) {
    final idx = _controller.pages.indexWhere((p) => p.id == pageId);
    if (idx < 0) return;
    // Unterhalb des Suchfensters anzeigen, damit es den Treffer nicht verdeckt.
    _canvasKey.currentState?.revealOnPage(idx, rect, anchorY: 0.62);
  }

  /// Übernimmt einen Suchauftrag aus der Bibliothek, sobald die Seiten da sind.
  void _checkSearchRequest() {
    final pending = ref.read(searchRequestProvider);
    if (pending == null ||
        pending.notebookId != widget.notebookId ||
        _controller.pages.isEmpty) {
      return;
    }
    final r = ref.read(searchRequestProvider.notifier).take(widget.notebookId);
    if (r != null) _openSearch(r);
  }

  Future<void> _insertPage(int index) async {
    Haptics.light();
    final pages = _controller.pages;
    final likeId = pages.isEmpty
        ? null
        : pages[(index - 1).clamp(0, pages.length - 1)].id;
    final id = await _controller.insertPage(index, likePageId: likeId);
    await _jumpToPageId(id);
  }

  Future<void> _duplicatePage(String pageId) async {
    Haptics.light();
    final id = await _controller.duplicatePage(pageId);
    await _jumpToPageId(id);
  }

  Future<void> _deletePage(String pageId) async {
    final l = AppLocalizations.of(context);
    Haptics.medium();
    final page = await _controller.deletePage(pageId);
    if (!mounted) return;
    if (page == null) {
      showToast(context, l.lastPageCannotDelete);
      return;
    }
    showToast(
      context,
      l.pageDeleted,
      actionLabel: l.undo,
      onAction: () => _controller.restorePage(page),
    );
  }

  Future<void> _changeTemplate(String pageId) async {
    final meta = _controller.pages.firstWhere((p) => p.id == pageId);
    final choice = await showTemplateSheet(
      context,
      template: PaperTemplate
          .values[meta.template.clamp(0, PaperTemplate.values.length - 1)],
      paperColor: meta.paperColor,
      landscape: meta.width > meta.height,
    );
    if (choice == null) return;
    Haptics.light();
    final ids = choice.allPages
        ? [
            for (final p in _controller.pages)
              if (p.template != PaperTemplate.cover.index) p.id,
          ]
        : [pageId];
    await ref
        .read(repositoryProvider)
        .setPageStyle(
          ids,
          template: choice.template,
          paperColor: choice.paperColor,
        );
  }

  Future<void> _sharePagePng(String pageId, BuildContext anchor) async {
    final l = AppLocalizations.of(context);
    final labels = plannerLabels(context);
    final title = _title;
    try {
      await _controller.flush();
      final page = await ref.read(repositoryProvider).getPage(pageId);
      if (!mounted) return;
      final index = _controller.pages.indexWhere((p) => p.id == pageId) + 1;
      final bytes = await withProgress(
        context,
        l.exporting,
        () => exportPagePng(
          page,
          _controller.pdfCache,
          labels,
          cover: _controller.cover,
        ),
      );
      if (!anchor.mounted) return;
      await shareFile(
        anchor,
        bytes: bytes,
        fileName: safeFileName('$title – ${l.pageNumber(index)}', 'png'),
        mimeType: 'image/png',
      );
    } catch (_) {
      if (mounted) showToast(context, l.exportFailed);
    }
  }

  Future<void> _sharePdf(BuildContext anchor) async {
    final l = AppLocalizations.of(context);
    final labels = plannerLabels(context);
    final title = _title;
    try {
      final bytes = await withProgress(context, l.exporting, () async {
        final pages = await _controller.pagesForExport();
        return exportPdf(
          pages,
          _controller.pdfCache,
          labels,
          title: title,
          cover: _controller.cover,
        );
      });
      if (!anchor.mounted) return;
      await shareFile(
        anchor,
        bytes: bytes,
        fileName: safeFileName(title, 'pdf'),
        mimeType: 'application/pdf',
      );
    } catch (_) {
      if (mounted) showToast(context, l.exportFailed);
    }
  }

  void _shareMenu(BuildContext anchor) {
    final l = AppLocalizations.of(context);
    showPopoverMenu(anchor, [
      MenuAction(
        label: l.sharePdf,
        icon: CupertinoIcons.doc_richtext,
        onSelected: () => _sharePdf(anchor),
      ),
      if (_controller.pages.isNotEmpty)
        MenuAction(
          label: l.sharePagePng,
          icon: CupertinoIcons.photo,
          onSelected: () => _sharePagePng(
            _controller
                .pages[_currentPage.clamp(0, _controller.pages.length - 1)]
                .id,
            anchor,
          ),
        ),
    ]);
  }

  Future<void> _insertPdf() async {
    final at = (_currentPage + 1).clamp(0, _controller.pages.length);
    final before = _controller.pages.length;
    final ok = await importPdfInto(
      context,
      ref,
      widget.notebookId,
      atIndex: at,
    );
    if (!ok || !mounted) return;
    for (var i = 0; i < 40 && _controller.pages.length == before; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _canvasKey.currentState?.scrollToPage(at),
    );
  }

  Future<void> _insertImage() async {
    final l = AppLocalizations.of(context);
    if (_controller.pages.isEmpty) return;
    final picked = await pickImage();
    if (picked == null || !mounted) return;
    final page =
        _controller.pages[_currentPage.clamp(0, _controller.pages.length - 1)];
    final ok = await _controller.insertImage(page.id, picked);
    if (!mounted) return;
    if (!ok) {
      showToast(context, l.imageInsertFailed);
      return;
    }
    Haptics.medium();
    // Zum Verschieben/Vergrößern gleich das Lasso aktivieren.
    ref.read(toolSettingsProvider.notifier).selectTool(EditorTool.lasso);
  }

  void _paste() {
    if (_controller.pages.isEmpty) return;
    final page =
        _controller.pages[_currentPage.clamp(0, _controller.pages.length - 1)];
    Haptics.light();
    _controller.paste(page.id);
    ref.read(toolSettingsProvider.notifier).selectTool(EditorTool.lasso);
  }

  /// Tastatur (iPad-Tastatur/Browser): Auswahl löschen, kopieren, einfügen.
  /// Während ein Textfeld bearbeitet wird, bekommt es alle Tasten.
  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent || _controller.editing != null) {
      return KeyEventResult.ignored;
    }
    // Tippen in ein Textfeld (z. B. die Suche) nicht abfangen.
    final focus = FocusManager.instance.primaryFocus;
    if (focus != null &&
        focus != node &&
        focus.context?.findAncestorWidgetOfExactType<EditableText>() != null) {
      return KeyEventResult.ignored;
    }
    final keys = HardwareKeyboard.instance;
    final cmd = keys.isControlPressed || keys.isMetaPressed;
    final sel = _controller.selection.isNotEmpty;
    final k = e.logicalKey;
    if (sel &&
        (k == LogicalKeyboardKey.delete || k == LogicalKeyboardKey.backspace)) {
      _controller.deleteSelection();
    } else if (sel && cmd && k == LogicalKeyboardKey.keyC) {
      _controller.copySelection();
    } else if (sel && cmd && k == LogicalKeyboardKey.keyX) {
      _controller.cutSelection();
    } else if (sel && cmd && k == LogicalKeyboardKey.keyD) {
      _controller.duplicateSelection();
    } else if (cmd &&
        k == LogicalKeyboardKey.keyV &&
        _controller.hasClipboard) {
      _paste();
    } else if (cmd && k == LogicalKeyboardKey.keyF) {
      _openSearch();
    } else if (k == LogicalKeyboardKey.escape && _search != null) {
      _closeSearch();
    } else if (sel && k == LogicalKeyboardKey.escape) {
      _controller.clearSelection();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // -------------------------------------------------------------- Build

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    ref.listen(searchRequestProvider, (_, next) {
      if (next?.notebookId == widget.notebookId) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _checkSearchRequest();
        });
      }
    });
    final nb = ref.watch(_notebookProvider(widget.notebookId));
    final notebook = nb.value;
    if (nb.hasValue &&
        (notebook == null || notebook.deletedAt != null) &&
        !_goneReported) {
      _goneReported = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => widget.onNotebookGone(),
      );
    }
    _title = notebook?.title ?? '';
    if (notebook != null) {
      _controller.updateCover(
        CoverStyle(
          CoverPattern.values[notebook.coverPattern.clamp(
            0,
            CoverPattern.values.length - 1,
          )],
          Color(notebook.coverColor),
          title: notebook.title,
        ),
      );
    }
    final pageCount = _controller.pages.length;

    final actions = PageActions(
      select: _selectPage,
      insert: _insertPage,
      duplicate: _duplicatePage,
      delete: _deletePage,
      changeTemplate: _changeTemplate,
      sharePng: _sharePagePng,
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true):
            _controller.undo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true):
            _controller.undo,
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
          shift: true,
        ): _controller.redo,
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true):
            _controller.redo,
        const SingleActivator(LogicalKeyboardKey.keyY, control: true):
            _controller.redo,
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Column(
          children: [
            _Collapsible(
              collapsed: widget.collapsed,
              child: EditorToolRow(
                controller: _controller,
                title: _title,
                sidebarOpen: widget.sidebarOpen,
                onToggleSidebar: widget.onToggleSidebar,
                onRename: () => _rename(_title),
                onAddPage: () => _insertPage(pageCount),
                onInsertPdf: _insertPdf,
                onFit: () => _canvasKey.currentState?.resetZoom(),
                onShare: _shareMenu,
                onInsertImage: _insertImage,
                onSearch: () => _search == null ? _openSearch() : _closeSearch(),
                searchOpen: _search != null,
                onCollapse: widget.onToggleCollapsed,
              ),
            ),
            Expanded(
              child: Row(
                children: [
                  // Seitenleiste gleitet herein
                  ClipRect(
                    child: AnimatedContainer(
                      duration: _barDuration,
                      curve: _barCurve,
                      width: widget.sidebarOpen && !widget.collapsed
                          ? kPagesSidebarWidth
                          : 0,
                      child: OverflowBox(
                        alignment: Alignment.centerRight,
                        minWidth: kPagesSidebarWidth,
                        maxWidth: kPagesSidebarWidth,
                        child: PagesSidebar(
                          controller: _controller,
                          currentPage: _currentPage,
                          actions: actions,
                          onClose: widget.onToggleSidebar,
                        ),
                      ),
                    ),
                  ),
                  Expanded(child: _canvasStack(l, pageCount)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _canvasStack(AppLocalizations l, int pageCount) {
    final collapsed = widget.collapsed;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    return Stack(
      children: [
        Positioned.fill(
          child: EditorCanvas(
            key: _canvasKey,
            controller: _controller,
            topInset: collapsed ? 12 : 64,
            onCurrentPage: (i) {
              if (mounted && i != _currentPage) {
                setState(() => _currentPage = i);
              }
            },
          ),
        ),
        // Optionsleiste (Stiftart, Stärke, Farbe)
        AnimatedPositioned(
          duration: _barDuration,
          curve: _barCurve,
          left: 0,
          right: 0,
          top: collapsed || _search != null ? -70 : 8,
          child: AnimatedOpacity(
            duration: _barDuration,
            opacity: collapsed || _search != null ? 0 : 1,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: narrow ? 8 : 104),
              child: Center(
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) =>
                      ToolOptionsBar(controller: _controller, onPaste: _paste),
                ),
              ),
            ),
          ),
        ),
        // Widerrufen / Wiederholen links oben (schmal: rechts unten)
        AnimatedPositioned(
          duration: _barDuration,
          curve: _barCurve,
          left: narrow ? null : 12,
          right: narrow ? 12 : null,
          top: narrow ? null : (collapsed ? -70 : 8),
          bottom: narrow ? MediaQuery.paddingOf(context).bottom + 12 : null,
          child: AnimatedOpacity(
            duration: _barDuration,
            opacity: collapsed ? 0 : 1,
            child: UndoRedoPill(controller: _controller),
          ),
        ),
        // Eingeklappt: kleine schwebende Leiste
        AnimatedPositioned(
          duration: _barDuration,
          curve: _barCurve,
          right: 12,
          top: collapsed ? 8 : -60,
          child: _FloatingPill(
            children: [
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(40, 40),
                onPressed: _controller.canUndo ? _controller.undo : null,
                child: const Icon(CupertinoIcons.arrow_uturn_left, size: 20),
              ),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(40, 40),
                onPressed: _controller.canRedo ? _controller.redo : null,
                child: const Icon(CupertinoIcons.arrow_uturn_right, size: 20),
              ),
              Tooltip(
                message: l.showToolbar,
                child: CupertinoButton(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(40, 40),
                  onPressed: widget.onToggleCollapsed,
                  child: const Icon(CupertinoIcons.chevron_down, size: 20),
                ),
              ),
            ],
          ),
        ),
        // Suche im Notizbuch
        Positioned(
          top: collapsed ? 60 : 8,
          right: narrow ? 8 : 12,
          left: narrow ? 8 : null,
          width: narrow ? null : 360,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(
                scale: Tween(begin: 0.96, end: 1.0).animate(a),
                alignment: Alignment.topRight,
                child: child,
              ),
            ),
            child: _search == null
                ? const SizedBox.shrink()
                : NotebookSearchPanel(
                    key: ValueKey(_searchKey),
                    controller: _controller,
                    initialQuery: _search!.query,
                    initialPageId: _search!.pageId,
                    onReveal: _revealHit,
                    onClose: _closeSearch,
                  ),
          ),
        ),
        // Seitenanzeige „1 von 3“ (antippen öffnet die Seitenleiste)
        if (pageCount > 0)
          Positioned(
            left: 16,
            bottom: MediaQuery.paddingOf(context).bottom + 16,
            child: GestureDetector(
              onTap: widget.onToggleSidebar,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: (context.isDark ? Colors.black : Colors.white)
                      .withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(color: Color(0x22000000), blurRadius: 8),
                  ],
                ),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Text(
                    l.pageOf((_currentPage + 1).clamp(1, pageCount), pageCount),
                    key: ValueKey('$_currentPage/$pageCount'),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: context.secondaryLabel,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FloatingPill extends StatelessWidget {
  const _FloatingPill({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.isDark ? const Color(0xFF2C2C2E) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}
