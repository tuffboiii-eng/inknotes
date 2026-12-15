import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme.dart';

/// Auftrag aus der Bibliothekssuche: Notizbuch öffnen, Suche mit [query]
/// zeigen und zu [pageId] springen.
class SearchRequest {
  const SearchRequest(this.notebookId, this.query, {this.pageId});
  final String notebookId;
  final String query;
  final String? pageId;
}

class SearchRequestNotifier extends Notifier<SearchRequest?> {
  @override
  SearchRequest? build() => null;

  void request(SearchRequest r) => state = r;

  /// Holt den Auftrag für [notebookId] ab (und löscht ihn).
  SearchRequest? take(String notebookId) {
    final r = state;
    if (r == null || r.notebookId != notebookId) return null;
    state = null;
    return r;
  }
}

final searchRequestProvider =
    NotifierProvider<SearchRequestNotifier, SearchRequest?>(
      SearchRequestNotifier.new,
    );

/// Textausschnitt, in dem der Suchbegriff fett und gelb hinterlegt ist.
class HighlightedSnippet extends StatelessWidget {
  const HighlightedSnippet(
    this.text,
    this.query, {
    super.key,
    this.style,
    this.maxLines = 2,
  });

  final String text;
  final String query;
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final base =
        style ?? TextStyle(fontSize: 14, color: context.label, height: 1.3);
    final q = query.trim().toLowerCase();
    final spans = <TextSpan>[];
    if (q.isEmpty) {
      spans.add(TextSpan(text: text));
    } else {
      final lower = text.toLowerCase();
      var from = 0;
      while (true) {
        final at = lower.indexOf(q, from);
        if (at < 0) break;
        if (at > from) spans.add(TextSpan(text: text.substring(from, at)));
        spans.add(
          TextSpan(
            text: text.substring(at, at + q.length),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              backgroundColor: const Color(0x66FFD60A),
              color: context.label,
            ),
          ),
        );
        from = at + q.length;
      }
      if (from < text.length) spans.add(TextSpan(text: text.substring(from)));
    }
    return Text.rich(
      TextSpan(style: base, children: spans),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// Kleines Symbol: Treffer in Handschrift oder in getipptem Text.
class HitKindIcon extends StatelessWidget {
  const HitKindIcon({super.key, required this.handwriting});
  final bool handwriting;

  @override
  Widget build(BuildContext context) => Icon(
    handwriting ? CupertinoIcons.pencil_outline : CupertinoIcons.textformat,
    size: 15,
    color: context.secondaryLabel,
  );
}
