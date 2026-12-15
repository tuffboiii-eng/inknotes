import 'package:intl/intl.dart';

import '../../core/settings.dart';
import '../../data/database.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../models/enums.dart';

/// Referenz auf ein Bibliotheksobjekt – wird beim Drag & Drop transportiert.
class ItemRef {
  const ItemRef.folder(this.id) : isFolder = true;
  const ItemRef.notebook(this.id) : isFolder = false;

  final String id;
  final bool isFolder;

  @override
  bool operator ==(Object other) =>
      other is ItemRef && other.id == id && other.isFolder == isFolder;
  @override
  int get hashCode => Object.hash(id, isFolder);
}

/// Ein Eintrag im Raster: Ordner oder Notizbuch.
sealed class LibraryItem {
  const LibraryItem();
  String get id;
  String get title;
  bool get isFavorite;
  DateTime get createdAt;
  DateTime get updatedAt;
  DateTime? get deletedAt;
  ItemRef get ref;
}

class FolderItem extends LibraryItem {
  const FolderItem(this.folder);
  final Folder folder;
  @override
  String get id => folder.id;
  @override
  String get title => folder.name;
  @override
  bool get isFavorite => folder.isFavorite;
  @override
  DateTime get createdAt => folder.createdAt;
  @override
  DateTime get updatedAt => folder.updatedAt;
  @override
  DateTime? get deletedAt => folder.deletedAt;
  @override
  ItemRef get ref => ItemRef.folder(folder.id);
}

class NotebookItem extends LibraryItem {
  const NotebookItem(this.notebook);
  final Notebook notebook;
  @override
  String get id => notebook.id;
  @override
  String get title => notebook.title;
  @override
  bool get isFavorite => notebook.isFavorite;
  @override
  DateTime get createdAt => notebook.createdAt;
  @override
  DateTime get updatedAt => notebook.updatedAt;
  @override
  DateTime? get deletedAt => notebook.deletedAt;
  @override
  ItemRef get ref => ItemRef.notebook(notebook.id);
}

/// Sortiert nach Einstellung; Ordner stehen immer vor Notizbüchern.
List<LibraryItem> sortItems(
  Iterable<Folder> folders,
  Iterable<Notebook> notebooks,
  AppSettings settings,
) {
  int compare(LibraryItem a, LibraryItem b) {
    final r = switch (settings.sortMode) {
      SortMode.modified => a.updatedAt.compareTo(b.updatedAt),
      SortMode.created => a.createdAt.compareTo(b.createdAt),
      SortMode.title => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
    };
    return settings.sortAscending ? r : -r;
  }

  final f = folders.map<LibraryItem>(FolderItem.new).toList()..sort(compare);
  final n = notebooks.map<LibraryItem>(NotebookItem.new).toList()
    ..sort(compare);
  return [...f, ...n];
}

/// „Heute, 14:05“ / „Gestern, 09:12“ / „3. Dez. 2026“.
String formatItemDate(DateTime date, AppLocalizations l10n, String locale) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final time = DateFormat.Hm(locale).format(date);
  if (day == today) return '${l10n.today}, $time';
  if (day == today.subtract(const Duration(days: 1))) {
    return '${l10n.yesterday}, $time';
  }
  return DateFormat.yMMMd(locale).format(date);
}
