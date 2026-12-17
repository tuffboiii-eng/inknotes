import 'accessories/accessory_state.dart';
import 'accessories/recorder_card.dart';
import 'accessories/recorder_model.dart';
import 'accessories/ruler_overlay.dart';
import 'accessories/timer_card.dart';
import 'accessories/zoom_window.dart';

import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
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
import '../scanner/scan_insert.dart';
import '../search/notebook_search_panel.dart';
import '../search/search_widgets.dart';
import 'canvas/editor_canvas.dart';
import 'editor_controller.dart';
import 'open_tabs.dart';
import 'pages/pages_sidebar.dart';
import 'pages/template_sheet.dart';
import 'tool_settings.dart';
import 'toolbar/editor_chrome.dart';
import 'toolbar/editor_theme.dart';
import 'toolbar/editor_toolbar.dart';
import 'toolbar/tool_popovers.dart';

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

    // Der Editor ist immer dunkel (auch Menüs, Dialoge, Seitenleiste).
    return Theme(
      data: _darkTheme,
      child: Scaffold(
        backgroundColor: EditorColors.workspace,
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
                        onLibrary: _toLibrary,
                        onNotebookGone: () => _closeTab(active),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final _darkTheme = buildTheme(Brightness.dark);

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
    required this.onLibrary,
    required this.onNotebookGone,
  });

  final VoidCallback onLibrary;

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

  /// Offenes Werkzeug-Popover (höchstens eines) und sein Knopf.
  EditorPopover? _popover;
  GlobalKey? _popoverAnchor;

  /// Zuletzt benutzter Stift der Stiftgruppe (Stift oder Textmarker).
  EditorTool _lastInk = EditorTool.pen;

  /// Unterleiste ausgeblendet (aktives Werkzeug erneut angetippt).
  bool _subBarHidden = false;
  final _stackKey = GlobalKey();
  final _moreKey = GlobalKey();
  final Map<ToolbarItem, GlobalKey> _toolKeys = {
    for (final i in ToolbarItem.values) i: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_onChanged);
    ref.read(repositoryProvider).markNotebookOpened(widget.notebookId);
    AccessoryState.instance.addListener(_onAccessories);
    RecorderModel.instance.attach(
      ref.read(repositoryProvider),
      widget.notebookId,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onChanged);
    AccessoryState.instance.removeListener(_onAccessories);
    RecorderModel.instance.detach();
    // Zubehör schließen (nach dem Frame – die Leiste hört noch zu).
    Future.microtask(AccessoryState.instance.reset);
    _controller.dispose(); // speichert ausstehende Änderungen
    super.dispose();
  }

  void _onAccessories() {
    if (mounted) setState(() {});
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

  /// Dokument mit der Kamera scannen und als neue Seite(n) hinter der
  /// aktuellen Seite einfügen.
  Future<void> _scanDocument() async {
    _closePopover();
    final at = (_currentPage + 1).clamp(0, _controller.pages.length);
    final before = _controller.pages.length;
    final n = await scanIntoNotebook(
      context,
      ref,
      widget.notebookId,
      atIndex: at,
    );
    if (n <= 0 || !mounted) return;
    for (var i = 0; i < 80 && _controller.pages.length == before; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _canvasKey.currentState?.scrollToPage(at),
    );
  }

  /// Einfügen-Menü am Bild-Werkzeug: Bild, Dokument scannen, PDF.
  void _insertMenu(BuildContext anchor) {
    final l = AppLocalizations.of(context);
    showPopoverMenu(anchor, [
      MenuAction(
        label: l.insertImage,
        icon: LucideIcons.image,
        onSelected: _insertImage,
      ),
      MenuAction(
        label: l.scanDocument,
        icon: LucideIcons.scanLine,
        onSelected: _scanDocument,
      ),
      MenuAction(
        label: l.insertPdf,
        icon: LucideIcons.fileText,
        onSelected: _insertPdf,
      ),
    ]);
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
    final n = ref.read(toolSettingsProvider.notifier);
    final toolKeys = {
      LogicalKeyboardKey.keyP: EditorTool.pen,
      LogicalKeyboardKey.keyH: EditorTool.highlighter,
      LogicalKeyboardKey.keyE: EditorTool.eraser,
      LogicalKeyboardKey.keyL: EditorTool.lasso,
      LogicalKeyboardKey.keyS: EditorTool.shape,
      LogicalKeyboardKey.keyT: EditorTool.text,
      LogicalKeyboardKey.keyK: EditorTool.laser,
      LogicalKeyboardKey.keyG: EditorTool.hand,
    };
    if (k == LogicalKeyboardKey.escape && _popover != null) {
      _closePopover();
    } else if (!cmd && toolKeys.containsKey(k)) {
      _closePopover();
      n.selectTool(toolKeys[k]!);
      setState(() => _subBarHidden = false);
    } else if (!cmd && k == LogicalKeyboardKey.arrowRight) {
      _canvasKey.currentState?.nextPage();
    } else if (!cmd && k == LogicalKeyboardKey.arrowLeft) {
      _canvasKey.currentState?.previousPage();
    } else if (cmd && k == LogicalKeyboardKey.keyA) {
      final id = _currentPageId();
      if (id != null && _controller.selectAll(id)) {
        n.selectTool(EditorTool.lasso);
      }
    } else if (cmd && k == LogicalKeyboardKey.digit0) {
      _canvasKey.currentState?.resetZoom();
    } else if (sel &&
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

  // ---------------------------------------------------------- Popover

  void _closePopover() {
    if (_popover == null) return;
    setState(() {
      _popover = null;
      _popoverAnchor = null;
    });
  }

  /// Öffnet [p] am Knopf [anchor]; ist es dort schon offen und [toggle]
  /// gesetzt, wird es geschlossen (höchstens ein Popover gleichzeitig).
  void _openPopover(EditorPopover p, GlobalKey? anchor, {bool toggle = true}) {
    setState(() {
      if (toggle && _popover == p && _popoverAnchor == anchor) {
        _popover = null;
        _popoverAnchor = null;
      } else {
        _popover = p;
        _popoverAnchor = anchor;
      }
    });
  }

  /// Kopfleiste: Antippen wählt das Werkzeug (die Unterleiste zeigt Arten,
  /// Stärken und Farben); erneutes Antippen des aktiven Werkzeugs blendet
  /// die Unterleiste aus bzw. wieder ein.
  void _onToolbarItem(ToolbarItem i) {
    final t = ref.read(toolSettingsProvider);
    final key = _toolKeys[i];
    if (i == ToolbarItem.image) {
      _closePopover();
      final anchor = key?.currentContext;
      if (anchor != null) {
        _insertMenu(anchor);
      } else {
        _insertImage();
      }
      return;
    }
    if (i == ToolbarItem.elements) {
      _openPopover(EditorPopover.elements, key);
      return;
    }
    if (i == ToolbarItem.accessories) {
      _openPopover(EditorPopover.accessories, key);
      return;
    }
    var tool = toolOf(i)!;
    final ink = t.tool == EditorTool.pen || t.tool == EditorTool.highlighter;
    if (i == ToolbarItem.pen) tool = ink ? t.tool : _lastInk;
    if (t.tool == tool) {
      // Erneut angetippt: Unterleiste aus- bzw. wieder einblenden.
      _popover = null;
      _popoverAnchor = null;
      setState(() => _subBarHidden = !_subBarHidden);
      return;
    }
    _closePopover();
    setState(() => _subBarHidden = false);
    ref.read(toolSettingsProvider.notifier).selectTool(tool);
  }

  String? _currentPageId() {
    final pages = _controller.pages;
    if (pages.isEmpty) return null;
    return pages[_currentPage.clamp(0, pages.length - 1)].id;
  }

  /// Rechteck des Knopfs, an dem das Popover hängt, in Koordinaten der
  /// Arbeitsfläche.
  Rect? _anchorRect() {
    final key = _popover == EditorPopover.more ? _moreKey : _popoverAnchor;
    if (!identical(key, _lastAnchorKey)) {
      _lastAnchorKey = key;
      _lastAnchorRect = null;
    }
    final box = key?.currentContext?.findRenderObject() as RenderBox?;
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null ||
        stack == null ||
        !box.attached ||
        !stack.attached ||
        !box.hasSize) {
      // Knopf gerade nicht greifbar (z. B. beim Wechsel des Stifttyps wird
      // die Leiste neu aufgebaut): Box bleibt, wo sie war, statt zu springen.
      return _lastAnchorRect;
    }
    final tl = stack.globalToLocal(box.localToGlobal(Offset.zero));
    return _lastAnchorRect = tl & box.size;
  }

  GlobalKey? _lastAnchorKey;
  Rect? _lastAnchorRect;

  // ------------------------------------------------------------ Menüs

  void _titleMenu(BuildContext anchor) {
    _closePopover();
    final l = AppLocalizations.of(context);
    final tabs = ref.read(openTabsProvider);
    final lib = ref.read(libraryProvider).value;
    String titleOf(String id) =>
        lib?.notebooks
            .where((n) => n.id == id)
            .map((n) => n.title)
            .firstOrNull ??
        l.untitledNotebook;
    showPopoverMenu(anchor, [
      MenuAction(
        label: l.rename,
        icon: LucideIcons.pencilLine,
        onSelected: () => _rename(_title),
      ),
      MenuAction(
        label: l.library,
        icon: LucideIcons.house,
        onSelected: widget.onLibrary,
      ),
      for (final (i, id) in tabs.ids.indexed)
        MenuAction(
          label: titleOf(id),
          icon: LucideIcons.notebook,
          checked: id == widget.notebookId,
          dividerBefore: i == 0,
          onSelected: () {
            Haptics.selection();
            ref.read(openTabsProvider.notifier).activate(id);
          },
        ),
      MenuAction(
        label: l.closeTab,
        icon: LucideIcons.x,
        dividerBefore: true,
        onSelected: widget.onNotebookGone,
      ),
    ]);
  }

  void _pageMenu(BuildContext anchor) {
    _closePopover();
    final l = AppLocalizations.of(context);
    final id = _currentPageId();
    final meta = id == null
        ? null
        : _controller.pages.firstWhere((p) => p.id == id);
    showPopoverMenu(anchor, [
      MenuAction(
        label: l.insertPageAfter,
        icon: LucideIcons.filePlus2,
        onSelected: () => _insertPage(_currentPage + 1),
      ),
      MenuAction(
        label: l.insertPageBefore,
        icon: LucideIcons.filePlus,
        onSelected: () => _insertPage(_currentPage),
      ),
      MenuAction(
        label: l.insertPdf,
        icon: LucideIcons.fileText,
        onSelected: _insertPdf,
      ),
      MenuAction(
        label: l.scanDocument,
        icon: LucideIcons.scanLine,
        onSelected: _scanDocument,
      ),
      if (meta != null) ...[
        MenuAction(
          label: l.duplicatePage,
          icon: LucideIcons.copy,
          dividerBefore: true,
          onSelected: () => _duplicatePage(meta.id),
        ),
        if (!meta.isPdf)
          MenuAction(
            label: l.changeTemplate,
            icon: LucideIcons.layoutTemplate,
            onSelected: () => _changeTemplate(meta.id),
          ),
        if (!meta.isPdf)
          MenuAction(
            label: l.rotatePage,
            icon: LucideIcons.rotateCw,
            onSelected: () => _rotatePage(meta.id),
          ),
        MenuAction(
          label: meta.bookmarked ? l.removeBookmark : l.bookmarkPage,
          icon: meta.bookmarked
              ? LucideIcons.bookmarkMinus
              : LucideIcons.bookmarkPlus,
          onSelected: () => _toggleBookmark(meta.id),
        ),
        MenuAction(
          label: l.pageOverview,
          icon: LucideIcons.layoutGrid,
          onSelected: () {
            if (!widget.sidebarOpen) widget.onToggleSidebar();
          },
        ),
        MenuAction(
          label: l.clearPage,
          icon: LucideIcons.eraser,
          dividerBefore: true,
          onSelected: _clearPage,
        ),
        MenuAction(
          label: l.deletePage,
          icon: LucideIcons.trash2,
          destructive: true,
          onSelected: () => _deletePage(meta.id),
        ),
      ],
    ]);
  }

  Future<void> _rotatePage(String pageId) async {
    Haptics.light();
    await _controller.flush();
    await ref.read(repositoryProvider).rotatePage(pageId);
  }

  Future<void> _toggleBookmark(String pageId) async {
    final meta = _controller.pages.where((p) => p.id == pageId).firstOrNull;
    if (meta == null) return;
    Haptics.selection();
    await ref
        .read(repositoryProvider)
        .setPageBookmark(pageId, !meta.bookmarked);
  }

  void _clearPage() {
    final id = _currentPageId();
    if (id == null) return;
    final ink = _controller.ink(id);
    if (ink.strokes.isEmpty && ink.elements.isEmpty) return;
    final l = AppLocalizations.of(context);
    Haptics.medium();
    _controller.clearPage(id);
    showToast(
      context,
      l.pageCleared,
      actionLabel: l.undo,
      onAction: _controller.undo,
    );
  }

  void _showShortcuts() {
    final l = AppLocalizations.of(context);
    final rows = <(String, String)>[
      ('P', l.toolPen),
      ('H', l.toolHighlighter),
      ('E', l.toolEraser),
      ('L', l.toolLasso),
      ('S', l.toolShapes),
      ('T', l.toolText),
      ('K', l.toolLaser),
      ('G', l.toolHand),
      ('⌘ Z / ⇧⌘ Z', '${l.undo} / ${l.redo}'),
      ('⌘ C / ⌘ X / ⌘ V', '${l.copy} / ${l.cut} / ${l.paste}'),
      ('⌘ D', l.duplicate),
      ('⌘ A', l.selectAll),
      ('⌫', l.delete),
      ('← / →', '${l.previousPage} / ${l.nextPage}'),
      ('⌘ F', l.search),
      ('⌘ 0', l.fitPage),
      ('Esc', l.close),
    ];
    showDialog<void>(
      context: context,
      builder: (ctx) => Center(
        child: PopoverSurface(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.keyboardShortcuts,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  BarButton(
                    icon: LucideIcons.x,
                    tooltip: l.close,
                    size: 34,
                    onTap: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final (k, v) in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          v,
                          style: const TextStyle(color: EditorColors.text),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          k,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: EditorColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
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

    final actions = PageActions(
      select: _selectPage,
      insert: _insertPage,
      duplicate: _duplicatePage,
      delete: _deletePage,
      changeTemplate: _changeTemplate,
      sharePng: _sharePagePng,
      scan: _scanDocument,
    );

    final host = PopoverHost(
      controller: _controller,
      currentPageId: _currentPageId,
      close: _closePopover,
      paste: _paste,
      clearPage: _clearPage,
      toggleToolbars: widget.onToggleCollapsed,
      showShortcuts: _showShortcuts,
    );

    final t = ref.watch(toolSettingsProvider);
    if (t.tool == EditorTool.pen || t.tool == EditorTool.highlighter) {
      _lastInk = t.tool;
    }
    // Breit genug: Werkzeuge mittig in der Kopfleiste, sonst eigene Zeile.
    final toolsInNav = MediaQuery.sizeOf(context).width >= kToolsInNavWidth;
    final barsHeight = widget.collapsed
        ? 0.0
        : EditorMetrics.navHeight +
              (toolsInNav ? 0 : EditorMetrics.toolbarHeight);
    final tools = MainTools(
      keys: _toolKeys,
      openPopover: _popover,
      onItem: _onToolbarItem,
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
        child: Stack(
          key: _stackKey,
          children: [
            Column(
              children: [
                _Collapsible(
                  collapsed: widget.collapsed,
                  child: Column(
                    children: [
                      EditorNavBar(
                        controller: _controller,
                        title: _title,
                        sidebarOpen: widget.sidebarOpen,
                        searchOpen: _search != null,
                        moreOpen: _popover == EditorPopover.more,
                        moreKey: _moreKey,
                        onLibrary: widget.onLibrary,
                        onToggleSidebar: () {
                          _closePopover();
                          widget.onToggleSidebar();
                        },
                        onTitleMenu: _titleMenu,
                        onSearch: () {
                          _closePopover();
                          _search == null ? _openSearch() : _closeSearch();
                        },
                        onPageMenu: _pageMenu,
                        onScan: _scanDocument,
                        onShare: (a) {
                          _closePopover();
                          _shareMenu(a);
                        },
                        onMore: () =>
                            _openPopover(EditorPopover.more, _moreKey),
                        tools: toolsInNav ? tools : null,
                      ),
                      if (!toolsInNav) ToolRow(child: tools),
                    ],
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
                      Expanded(child: _canvasStack(l)),
                    ],
                  ),
                ),
              ],
            ),
            // Offenes Popover: ein Tippen außerhalb schließt es (ohne zu
            // zeichnen); die Leisten bleiben direkt bedienbar.
            if (_popover != null) ...[
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                top: barsHeight,
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (_) => _closePopover(),
                ),
              ),
            ],
            // Schwebende Unterleiste des Werkzeugs (über der Sperrfläche,
            // damit sie bei offenem Popover bedienbar bleibt).
            if (!widget.collapsed)
              AnimatedPositioned(
                duration: _barDuration,
                curve: _barCurve,
                left: widget.sidebarOpen ? kPagesSidebarWidth : 0,
                right: 0,
                top: barsHeight + 8,
                height: ToolSubBar.height,
                // Erneutes Antippen des Werkzeugs: gleitet nach oben weg.
                child: IgnorePointer(
                  ignoring: _subBarHidden,
                  child: AnimatedSlide(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    offset: _subBarHidden ? const Offset(0, -0.5) : Offset.zero,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: _subBarHidden ? 0 : 1,
                      child: Center(
                        child: ToolSubBar(
                          controller: _controller,
                          openPopover: _popover,
                          onOpen: _openPopover,
                          onClose: _closePopover,
                          currentPageId: _currentPageId,
                          onPaste: _paste,
                          onColor: (c) {
                            if (_controller.editing != null) {
                              _controller.updateEditingText(color: c);
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            // Name des gewählten Werkzeugs, kurz eingeblendet
            if (!widget.collapsed)
              AnimatedPositioned(
                duration: _barDuration,
                curve: _barCurve,
                left: widget.sidebarOpen ? kPagesSidebarWidth : 0,
                right: 0,
                top: barsHeight + (_subBarHidden ? 10 : ToolSubBar.height + 16),
                child: const Center(child: ToolHintBubble()),
              ),
            if (_popover != null) _popoverLayer(host, barsHeight),
          ],
        ),
      ),
    );
  }

  Widget _popoverLayer(PopoverHost host, double barsHeight) {
    final p = _popover!;
    final size = MediaQuery.sizeOf(context);
    final w = math.min(popoverWidth(p), size.width - 16);
    final anchor = _anchorRect();
    final ax = anchor?.center.dx ?? size.width / 2;
    final left = clampPopoverLeft(ax, w, size.width);
    final top = (anchor?.bottom ?? barsHeight) + 6;
    final maxH = math.max(
      200.0,
      size.height - top - MediaQuery.paddingOf(context).bottom - 90,
    );
    return Positioned(
      left: left,
      top: top,
      width: w,
      child: TweenAnimationBuilder<double>(
        key: ValueKey(p),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
        builder: (context, t, child) => Opacity(
          opacity: t,
          child: Transform.scale(
            scale: 0.96 + 0.04 * t,
            alignment: Alignment(((ax - left) / w) * 2 - 1, -1),
            child: child,
          ),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxH),
          child: PopoverSurface(
            width: w,
            padding: EdgeInsets.zero,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: ListenableBuilder(
                listenable: _controller,
                builder: (context, _) => buildEditorPopover(p, host),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _canvasStack(AppLocalizations l) {
    final collapsed = widget.collapsed;
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final pageCount = _controller.pages.length;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final current = pageCount == 0
        ? null
        : _controller.pages[_currentPage.clamp(0, pageCount - 1)];
    final acc = AccessoryState.instance;
    return Stack(
      children: [
        Positioned.fill(
          child: EditorCanvas(
            key: _canvasKey,
            controller: _controller,
            // Platz für die schwebende Unterleiste
            topInset: collapsed ? 56 : ToolSubBar.height + 14,
            bottomInset: 64 + bottomPad,
            onCurrentPage: (i) {
              if (mounted && i != _currentPage) {
                setState(() => _currentPage = i);
              }
            },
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
              BarButton(
                icon: LucideIcons.undo2,
                tooltip: l.undo,
                onTap: _controller.canUndo ? _controller.undo : null,
              ),
              BarButton(
                icon: LucideIcons.redo2,
                tooltip: l.redo,
                onTap: _controller.canRedo ? _controller.redo : null,
              ),
              BarButton(
                icon: LucideIcons.chevronsDown,
                tooltip: l.showToolbar,
                onTap: widget.onToggleCollapsed,
              ),
            ],
          ),
        ),
        // Suche im Notizbuch
        Positioned(
          top: collapsed ? 60 : ToolSubBar.height + 16,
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
        // Zubehör
        if (acc.rulerVisible) const Positioned.fill(child: RulerOverlay()),
        if (acc.zoomOpen && current != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ZoomWindow(
              key: ValueKey('zoom-${current.id}'),
              controller: _controller,
              page: current,
            ),
          ),
        if (acc.timerOpen || acc.recorderOpen)
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, c) => Stack(
                children: [
                  if (acc.timerOpen) TimerCard(area: c.biggest),
                  if (acc.recorderOpen) RecorderCard(area: c.biggest),
                ],
              ),
            ),
          ),
        // Seitennavigation unten mittig
        if (current != null && !acc.zoomOpen)
          Positioned(
            left: 0,
            right: 0,
            bottom: bottomPad + 12,
            child: Center(
              child: PageNavPill(
                index: _currentPage.clamp(0, pageCount - 1),
                count: pageCount,
                bookmarked: current.bookmarked,
                onPrevious: () => _canvasKey.currentState?.previousPage(),
                onNext: () => _canvasKey.currentState?.nextPage(),
                onOverview: () {
                  if (collapsed) widget.onToggleCollapsed();
                  if (!widget.sidebarOpen) widget.onToggleSidebar();
                },
                onBookmark: () => _toggleBookmark(current.id),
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
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: EditorColors.toolbar.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: EditorColors.hairline),
        boxShadow: const [
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 14,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}
