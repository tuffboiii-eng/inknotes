import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../library/widgets/popover_menu.dart';
import 'canvas/editor_canvas.dart';
import 'editor_controller.dart';
import 'toolbar/editor_toolbar.dart';

final _notebookProvider = StreamProvider.autoDispose.family<Notebook?, String>(
  (ref, id) => ref.watch(repositoryProvider).watchNotebook(id),
);

/// Editor eines Notizbuchs: Werkzeugleisten oben, Seiten darunter.
class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key, required this.notebookId});
  final String notebookId;

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen>
    with WidgetsBindingObserver {
  late final EditorController _controller = EditorController(
    notebookId: widget.notebookId,
    repo: ref.read(repositoryProvider),
  );
  final _canvasKey = GlobalKey<EditorCanvasState>();
  bool _collapsed = false;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onChanged);
    _controller.dispose(); // speichert ausstehende Änderungen
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _controller.flush();
  }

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

  Future<void> _addPage() async {
    await _controller.addPage();
    // Warten, bis die neue Seite im Stream angekommen ist.
    await Future<void>.delayed(const Duration(milliseconds: 120));
    WidgetsBinding.instance.addPostFrameCallback(
      (_) =>
          _canvasKey.currentState?.scrollToPage(_controller.pages.length - 1),
    );
  }

  void _toggleCollapsed() {
    Haptics.light();
    setState(() => _collapsed = !_collapsed);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final notebook = ref.watch(_notebookProvider(widget.notebookId)).value;
    final title = notebook?.title ?? '';
    final topPadding = MediaQuery.paddingOf(context).top;
    final barHeight = topPadding + kTopBarHeight;
    final optionsInset = _collapsed ? topPadding + 8 : barHeight + 64;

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
        child: Scaffold(
          backgroundColor: context.isDark
              ? const Color(0xFF111113)
              : const Color(0xFFE6E7EB),
          body: Stack(
            children: [
              Positioned.fill(
                child: EditorCanvas(
                  key: _canvasKey,
                  controller: _controller,
                  topInset: optionsInset,
                  onCurrentPage: (i) {
                    if (mounted && i != _currentPage) {
                      setState(() => _currentPage = i);
                    }
                  },
                ),
              ),
              // Obere Leiste (ein-/ausklappbar)
              AnimatedPositioned(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                left: 0,
                right: 0,
                top: _collapsed ? -barHeight - 70 : 0,
                child: Column(
                  children: [
                    EditorTopBar(
                      controller: _controller,
                      title: title,
                      onBack: () => Navigator.of(context).pop(),
                      onRename: () => _rename(title),
                      onAddPage: _addPage,
                      onFit: () => _canvasKey.currentState?.resetZoom(),
                      onCollapse: _toggleCollapsed,
                    ),
                    const SizedBox(height: 8),
                    const Center(child: ToolOptionsBar()),
                  ],
                ),
              ),
              // Eingeklappt: kleiner Knopf zum Wiederherstellen
              AnimatedPositioned(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                right: 12,
                top: _collapsed ? topPadding + 8 : -60,
                child: _FloatingPill(
                  children: [
                    CupertinoButton(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(40, 40),
                      onPressed: _controller.canUndo ? _controller.undo : null,
                      child: const Icon(
                        CupertinoIcons.arrow_uturn_left,
                        size: 20,
                      ),
                    ),
                    CupertinoButton(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(40, 40),
                      onPressed: _controller.canRedo ? _controller.redo : null,
                      child: const Icon(
                        CupertinoIcons.arrow_uturn_right,
                        size: 20,
                      ),
                    ),
                    Tooltip(
                      message: l.showToolbar,
                      child: CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        minimumSize: const Size(40, 40),
                        onPressed: _toggleCollapsed,
                        child: const Icon(
                          CupertinoIcons.chevron_down,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Seitenanzeige „1 von 3“
              if (_controller.pages.isNotEmpty)
                Positioned(
                  left: 16,
                  bottom: MediaQuery.paddingOf(context).bottom + 16,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: (context.isDark ? Colors.black : Colors.white)
                            .withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: const [
                          BoxShadow(color: Color(0x22000000), blurRadius: 8),
                        ],
                      ),
                      child: Text(
                        l.pageOf(
                          (_currentPage + 1).clamp(1, _controller.pages.length),
                          _controller.pages.length,
                        ),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: context.secondaryLabel,
                        ),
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
