import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/haptics.dart';
import '../../core/theme.dart';
import '../../data/providers.dart';
import '../../l10n/gen/app_localizations.dart';
import '../editor/editor_controller.dart';
import '../editor/toolbar/panels.dart';
import 'note_search.dart';
import 'page_text.dart';
import 'search_widgets.dart';
import 'text_indexer.dart';

/// Suche im geöffneten Notizbuch: Treffer nach Seiten gruppiert, mit
/// Vor/Zurück; Treffer werden auf den Seiten gelb hervorgehoben.
class NotebookSearchPanel extends ConsumerStatefulWidget {
  const NotebookSearchPanel({
    super.key,
    required this.controller,
    required this.onReveal,
    required this.onClose,
    this.initialQuery = '',
    this.initialPageId,
  });

  final EditorController controller;

  /// Springt zu einem Treffer (Seite + Rechteck in Seitenkoordinaten).
  final void Function(String pageId, Rect rect) onReveal;
  final VoidCallback onClose;
  final String initialQuery;
  final String? initialPageId;

  @override
  ConsumerState<NotebookSearchPanel> createState() =>
      _NotebookSearchPanelState();
}

class _Flat {
  const _Flat(this.hit, this.match);
  final NoteHit hit;
  final PageMatch match;
}

class _NotebookSearchPanelState extends ConsumerState<NotebookSearchPanel> {
  late final _text = TextEditingController(text: widget.initialQuery);
  final _focus = FocusNode();
  Timer? _debounce;
  List<NoteHit> _hits = const [];
  List<_Flat> _flat = const [];
  int _active = -1;
  bool _searching = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialQuery.isNotEmpty) {
      _run(revealPageId: widget.initialPageId);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), _run);
  }

  Future<void> _run({String? revealPageId}) async {
    final gen = ++_generation;
    final q = _text.text;
    setState(() => _searching = true);
    // Getippte Texte der offenen Seiten erst speichern.
    await widget.controller.flush();
    final hits = await searchNotes(
      ref.read(repositoryProvider),
      q,
      notebookId: widget.controller.notebookId,
    );
    if (!mounted || gen != _generation) return;
    // Reihenfolge wie im Notizbuch (die Seitenliste des Controllers ist maßgeblich).
    final order = {
      for (var i = 0; i < widget.controller.pages.length; i++)
        widget.controller.pages[i].id: i,
    };
    hits.sort(
      (a, b) => (order[a.pageId] ?? a.pageIndex).compareTo(
        order[b.pageId] ?? b.pageIndex,
      ),
    );
    final flat = [
      for (final h in hits)
        for (final m in h.matches) _Flat(h, m),
    ];
    setState(() {
      _searching = false;
      _hits = hits;
      _flat = flat;
      _active = -1;
    });
    _publish();
    if (flat.isNotEmpty && revealPageId != null) {
      final i = flat.indexWhere((f) => f.hit.pageId == revealPageId);
      _select(i < 0 ? 0 : i);
    }
  }

  void _publish() {
    final byPage = <String, List<Rect>>{};
    for (final f in _flat) {
      (byPage[f.hit.pageId] ??= []).add(f.match.rect);
    }
    final active = _active >= 0 && _active < _flat.length
        ? _flat[_active]
        : null;
    widget.controller.searchHighlights.value = SearchHighlights(
      byPage: byPage,
      activePage: active?.hit.pageId,
      activeRect: active?.match.rect,
    );
  }

  void _select(int i) {
    if (_flat.isEmpty) return;
    final idx = i % _flat.length;
    setState(() => _active = idx < 0 ? idx + _flat.length : idx);
    _publish();
    final f = _flat[_active];
    widget.onReveal(f.hit.pageId, f.match.rect);
  }

  void _step(int delta) {
    Haptics.selection();
    _select(_active < 0 ? (delta > 0 ? 0 : _flat.length - 1) : _active + delta);
  }

  int _pageNumber(NoteHit h) {
    final i = widget.controller.pages.indexWhere((p) => p.id == h.pageId);
    return (i < 0 ? h.pageIndex : i) + 1;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final query = _text.text.trim();
    final status = ref.watch(textIndexerProvider).status;

    return PanelSurface(
      padding: EdgeInsets.zero,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.6,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: CupertinoSearchTextField(
                      controller: _text,
                      focusNode: _focus,
                      placeholder: l.searchInNotebook,
                      onChanged: _onChanged,
                      onSubmitted: (_) => _flat.isEmpty ? null : _step(1),
                    ),
                  ),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    onPressed: widget.onClose,
                    child: Text(
                      l.done,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
            if (query.length >= 2)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 8, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _searching
                            ? l.searching
                            : _flat.isEmpty
                            ? l.noResults
                            : _active >= 0
                            ? l.hitOf(_active + 1, _flat.length)
                            : l.hitCount(_flat.length),
                        style: TextStyle(
                          fontSize: 13,
                          color: context.secondaryLabel,
                        ),
                      ),
                    ),
                    CupertinoButton(
                      padding: const EdgeInsets.all(6),
                      minimumSize: const Size(32, 32),
                      onPressed: _flat.isEmpty ? null : () => _step(-1),
                      child: const Icon(CupertinoIcons.chevron_up, size: 18),
                    ),
                    CupertinoButton(
                      padding: const EdgeInsets.all(6),
                      minimumSize: const Size(32, 32),
                      onPressed: _flat.isEmpty ? null : () => _step(1),
                      child: const Icon(CupertinoIcons.chevron_down, size: 18),
                    ),
                  ],
                ),
              ),
            if (_hits.isNotEmpty)
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 8),
                  children: [
                    for (final h in _hits) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                        child: Text(
                          l.pageNumber(_pageNumber(h)).toUpperCase(),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                            color: context.secondaryLabel,
                          ),
                        ),
                      ),
                      for (final m in h.matches)
                        _ResultRow(
                          selected:
                              _active >= 0 &&
                              identical(_flat[_active].match, m),
                          match: m,
                          query: query,
                          onTap: () => _select(
                            _flat.indexWhere((f) => identical(f.match, m)),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ValueListenableBuilder(
              valueListenable: status,
              builder: (context, s, _) {
                final note = !s.available
                    ? l.handwritingSearchAppOnly
                    : s.busy
                    ? l.recognitionProgress(s.done, s.total)
                    : null;
                if (note == null) return const SizedBox.shrink();
                return Container(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: context.separator)),
                  ),
                  child: Row(
                    children: [
                      if (s.busy) ...[
                        const CupertinoActivityIndicator(radius: 7),
                        const SizedBox(width: 8),
                      ] else ...[
                        Icon(
                          CupertinoIcons.info_circle,
                          size: 15,
                          color: context.secondaryLabel,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: Text(
                          note,
                          style: TextStyle(
                            fontSize: 12,
                            color: context.secondaryLabel,
                          ),
                        ),
                      ),
                    ],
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

class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.match,
    required this.query,
    required this.selected,
    required this.onTap,
  });

  final PageMatch match;
  final String query;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? context.accent.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: HitKindIcon(handwriting: match.handwriting),
            ),
            const SizedBox(width: 8),
            Expanded(child: HighlightedSnippet(match.snippet, query)),
          ],
        ),
      ),
    );
  }
}
