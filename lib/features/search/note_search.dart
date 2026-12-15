import '../../data/library_repository.dart';
import 'page_text.dart';

/// Treffer auf einer Seite eines Notizbuchs.
class NoteHit {
  const NoteHit({
    required this.notebookId,
    required this.pageId,
    required this.pageIndex,
    required this.matches,
  });

  final String notebookId;
  final String pageId;

  /// 0-basiert.
  final int pageIndex;
  final List<PageMatch> matches;
}

/// Durchsucht getippte Texte und erkannte Handschrift aller Seiten
/// (oder nur eines Notizbuchs).
Future<List<NoteHit>> searchNotes(
  LibraryRepository repo,
  String query, {
  String? notebookId,
  int maxHits = 300,
}) async {
  if (query.trim().length < 2) return const [];
  final texts = await repo.pageTexts(notebookId: notebookId);
  final out = <NoteHit>[];
  for (final t in texts) {
    final matches = findMatches(
      query,
      searchableLines(elements: t.elements, recognized: t.recognized),
    );
    if (matches.isEmpty) continue;
    out.add(
      NoteHit(
        notebookId: t.notebookId,
        pageId: t.pageId,
        pageIndex: t.sortIndex,
        matches: matches,
      ),
    );
    if (out.length >= maxHits) break;
  }
  return out;
}
