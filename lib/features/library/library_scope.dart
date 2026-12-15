import 'package:material_ui/material_ui.dart';

/// Bereiche der Bibliothek.
enum LibrarySection { documents, favorites, trash }

/// Navigationsbefehle, die tiefer liegende Ansichten an die Shell senden.
class LibraryScope extends InheritedWidget {
  const LibraryScope({
    super.key,
    required this.openFolder,
    required this.openNotebook,
    required this.showSection,
    required this.toggleSidebar,
    required this.isWide,
    required this.sidebarVisible,
    required this.openSettings,
    required super.child,
  });

  /// Öffnet einen Ordner (null = oberste Ebene) im Bereich „Dokumente“.
  final void Function(String? folderId) openFolder;
  final void Function(BuildContext context, String notebookId) openNotebook;
  final void Function(LibrarySection section) showSection;
  final VoidCallback toggleSidebar;
  final VoidCallback openSettings;
  final bool isWide;
  final bool sidebarVisible;

  static LibraryScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LibraryScope>()!;

  @override
  bool updateShouldNotify(LibraryScope old) =>
      old.isWide != isWide || old.sidebarVisible != sidebarVisible;
}
