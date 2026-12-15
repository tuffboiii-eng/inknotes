// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'InkNotes';

  @override
  String get documents => 'Dokumente';

  @override
  String get favorites => 'Favoriten';

  @override
  String get trash => 'Papierkorb';

  @override
  String get settings => 'Einstellungen';

  @override
  String get folders => 'Ordner';

  @override
  String get search => 'Suchen';

  @override
  String get searchHint => 'Titel und Notizen durchsuchen';

  @override
  String get newItem => 'Neu';

  @override
  String get newNotebook => 'Notizbuch';

  @override
  String get newFolder => 'Ordner';

  @override
  String get importPdf => 'PDF importieren';

  @override
  String get importPdfSoon => 'PDF-Import folgt in Phase 3.';

  @override
  String get createNotebookTitle => 'Neues Notizbuch';

  @override
  String get createFolderTitle => 'Neuer Ordner';

  @override
  String get untitledNotebook => 'Unbenanntes Notizbuch';

  @override
  String get untitledFolder => 'Neuer Ordner';

  @override
  String get title => 'Titel';

  @override
  String get name => 'Name';

  @override
  String get cover => 'Cover';

  @override
  String get paper => 'Papier';

  @override
  String get paperColor => 'Papierfarbe';

  @override
  String get format => 'Format';

  @override
  String get create => 'Erstellen';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get done => 'Fertig';

  @override
  String get save => 'Sichern';

  @override
  String get ok => 'OK';

  @override
  String get open => 'Öffnen';

  @override
  String get rename => 'Umbenennen';

  @override
  String get move => 'Bewegen';

  @override
  String get moveTo => 'Bewegen nach …';

  @override
  String get duplicate => 'Duplizieren';

  @override
  String get copySuffix => '(Kopie)';

  @override
  String get changeCover => 'Cover ändern';

  @override
  String get changeColor => 'Farbe ändern';

  @override
  String get addFavorite => 'Zu Favoriten';

  @override
  String get removeFavorite => 'Aus Favoriten entfernen';

  @override
  String get moveToTrash => 'In den Papierkorb';

  @override
  String get restore => 'Wiederherstellen';

  @override
  String get deletePermanently => 'Endgültig löschen';

  @override
  String get emptyTrash => 'Papierkorb leeren';

  @override
  String get emptyTrashConfirm =>
      'Alle Objekte im Papierkorb werden endgültig gelöscht. Dies kann nicht widerrufen werden.';

  @override
  String deleteConfirm(String name) {
    return '„$name“ wird endgültig gelöscht. Dies kann nicht widerrufen werden.';
  }

  @override
  String get trashInfo => 'Objekte werden nach 30 Tagen automatisch gelöscht.';

  @override
  String get trashEmpty => 'Der Papierkorb ist leer';

  @override
  String get noFavorites => 'Keine Favoriten';

  @override
  String get noFavoritesHint =>
      'Markiere Notizbücher oder Ordner mit dem Stern, um sie hier zu sehen.';

  @override
  String get emptyFolder => 'Noch keine Dokumente';

  @override
  String get emptyFolderHint =>
      'Tippe auf „Neu“, um ein Notizbuch oder einen Ordner zu erstellen.';

  @override
  String get noResults => 'Keine Treffer';

  @override
  String get select => 'Auswählen';

  @override
  String selectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Objekte ausgewählt',
      one: '1 Objekt ausgewählt',
      zero: 'Objekte auswählen',
    );
    return '$_temp0';
  }

  @override
  String itemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Objekte',
      one: '1 Objekt',
      zero: 'Leer',
    );
    return '$_temp0';
  }

  @override
  String pageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Seiten',
      one: '1 Seite',
    );
    return '$_temp0';
  }

  @override
  String get sortBy => 'Sortieren nach';

  @override
  String get sortModified => 'Änderungsdatum';

  @override
  String get sortCreated => 'Erstellungsdatum';

  @override
  String get sortTitle => 'Name';

  @override
  String get topLevel => 'Dokumente (oberste Ebene)';

  @override
  String movedTo(String name) {
    return 'Nach „$name“ bewegt';
  }

  @override
  String get movedToTrash => 'In den Papierkorb gelegt';

  @override
  String get undo => 'Widerrufen';

  @override
  String get appearance => 'Darstellung';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get language => 'Sprache';

  @override
  String get languageSystem => 'Systemsprache';

  @override
  String get about => 'Über';

  @override
  String get aboutText =>
      'Kostenlose, lokale Notiz-App. Keine Werbung, keine Abos, keine Cloud – deine Notizen bleiben auf diesem Gerät.';

  @override
  String get version => 'Version';

  @override
  String get templateBlank => 'Leer';

  @override
  String get templateLined => 'Liniert';

  @override
  String get templateGrid => 'Kariert';

  @override
  String get templateDotted => 'Gepunktet';

  @override
  String get templatePlanner => 'Planer';

  @override
  String get formatA4Portrait => 'A4 Hochformat';

  @override
  String get formatA4Landscape => 'A4 Querformat';

  @override
  String get formatLetter => 'US Letter';

  @override
  String get formatA5 => 'A5';

  @override
  String get editorComingSoon =>
      'Stifte, Radierer und Werkzeuge folgen in Phase 2.';

  @override
  String get today => 'Heute';

  @override
  String get yesterday => 'Gestern';

  @override
  String get back => 'Zurück';

  @override
  String get plannerWeek => 'Woche';

  @override
  String get plannerNotes => 'Notizen';

  @override
  String get addPage => 'Seite hinzufügen';

  @override
  String get redo => 'Wiederholen';

  @override
  String get toolPen => 'Stift';

  @override
  String get toolHighlighter => 'Textmarker';

  @override
  String get toolEraser => 'Radierer';

  @override
  String get toolLasso => 'Lasso';

  @override
  String get toolShapes => 'Formen';

  @override
  String get toolText => 'Text';

  @override
  String get toolImage => 'Bild';

  @override
  String get comingLater => 'Kommt in einer späteren Phase';

  @override
  String get penFountain => 'Füller';

  @override
  String get penBallpoint => 'Kugelschreiber';

  @override
  String get penPencil => 'Bleistift';

  @override
  String get penBrush => 'Pinsel';

  @override
  String get eraserStroke => 'Ganze Striche';

  @override
  String get eraserArea => 'Bereich';

  @override
  String get fingerDrawing => 'Mit Finger zeichnen';

  @override
  String get fingerDrawingHint =>
      'Aus: Finger scrollen und zoomen, nur der Stift schreibt.';

  @override
  String pageOf(int current, int total) {
    return '$current von $total';
  }

  @override
  String get hideToolbar => 'Werkzeuge ausblenden';

  @override
  String get showToolbar => 'Werkzeuge einblenden';

  @override
  String get chooseColor => 'Farbe wählen';

  @override
  String get addColor => 'Farbe hinzufügen';

  @override
  String get removeColor => 'Farbe entfernen';

  @override
  String get thickness => 'Stärke';

  @override
  String get fitPage => 'Auf Seite einpassen';

  @override
  String get gesturesHint =>
      '2 Finger tippen = Widerrufen · 3 Finger = Wiederholen';

  @override
  String get importingPdf => 'PDF wird importiert …';

  @override
  String get pdfImportFailed => 'Das PDF konnte nicht geöffnet werden.';

  @override
  String get pages => 'Seiten';

  @override
  String get insertPageBefore => 'Seite davor einfügen';

  @override
  String get insertPageAfter => 'Seite danach einfügen';

  @override
  String get duplicatePage => 'Seite duplizieren';

  @override
  String get deletePage => 'Seite löschen';

  @override
  String get pageDeleted => 'Seite gelöscht';

  @override
  String get lastPageCannotDelete =>
      'Die letzte Seite kann nicht gelöscht werden.';

  @override
  String get changeTemplate => 'Vorlage ändern';

  @override
  String get applyToAllPages => 'Auf alle Seiten anwenden';

  @override
  String get thisPage => 'Diese Seite';

  @override
  String get allPages => 'Alle Seiten';

  @override
  String get sharePdf => 'Als PDF teilen';

  @override
  String get sharePagePng => 'Seite als Bild teilen';

  @override
  String get exporting => 'Wird exportiert …';

  @override
  String get exportFailed => 'Export fehlgeschlagen.';

  @override
  String get share => 'Teilen';

  @override
  String get library => 'Bibliothek';

  @override
  String get closeTab => 'Tab schließen';

  @override
  String get insertPdf => 'PDF einfügen';

  @override
  String pageNumber(int n) {
    return 'Seite $n';
  }

  @override
  String get showPages => 'Seiten anzeigen';

  @override
  String get pdfPage => 'PDF-Seite';

  @override
  String get apply => 'Anwenden';

  @override
  String get templateCornell => 'Cornell';

  @override
  String get templateLegalPad => 'Notizblock';

  @override
  String get templateTodo => 'To-dos';

  @override
  String get templateMonthly => 'Monatsplaner';

  @override
  String get templateMusic => 'Notenpapier';

  @override
  String get templateCover => 'Titelseite';

  @override
  String get plannerMonth => 'Monat';

  @override
  String get plannerTodo => 'To-do';

  @override
  String get plannerSummary => 'Zusammenfassung';

  @override
  String get groupBasic => 'Klassisch';

  @override
  String get groupPlanning => 'Planung';

  @override
  String get groupMusic => 'Musik';

  @override
  String get paperTemplates => 'Papier-Vorlagen';

  @override
  String get covers => 'Umschläge';

  @override
  String get colorWhite => 'Weiß';

  @override
  String get colorCream => 'Creme';

  @override
  String get colorYellow => 'Gelb';

  @override
  String get colorGray => 'Grau';

  @override
  String get colorDark => 'Dunkel';

  @override
  String get size => 'Größe';

  @override
  String get titleLabel => 'Titel';

  @override
  String get coverToggle => 'Umschlag';

  @override
  String get coverToggleHint => 'Das Cover wird als erste Seite eingefügt.';

  @override
  String get portrait => 'Hochformat';

  @override
  String get landscape => 'Querformat';

  @override
  String get importItem => 'Importieren';

  @override
  String get imageItem => 'Bild';

  @override
  String get newDocument => 'Neu';

  @override
  String get moreItems => 'Mehr';

  @override
  String get quickNote => 'Schnellnotiz';

  @override
  String get close => 'Schließen';

  @override
  String get coverToggleOff => 'Ohne Deckblatt';

  @override
  String get lassoHint => 'Inhalte umkreisen, um sie auszuwählen';

  @override
  String get paste => 'Einfügen';

  @override
  String get bold => 'Fett';

  @override
  String get copy => 'Kopieren';

  @override
  String get cut => 'Ausschneiden';

  @override
  String get delete => 'Löschen';

  @override
  String get color => 'Farbe';

  @override
  String get editText => 'Bearbeiten';

  @override
  String get insertImage => 'Bild einfügen';

  @override
  String get imageInsertFailed => 'Das Bild konnte nicht eingefügt werden.';

  @override
  String get shapeLine => 'Linie';

  @override
  String get shapeTriangle => 'Dreieck';

  @override
  String get shapeRectangle => 'Rechteck';

  @override
  String get shapePolygon => 'Vieleck';

  @override
  String get shapeEllipse => 'Ellipse';

  @override
  String get textPlaceholder => 'Text eingeben';

  @override
  String get inNotes => 'In Notizen';

  @override
  String get searchInNotebook => 'Im Notizbuch suchen';

  @override
  String get searching => 'Suche …';

  @override
  String hitCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Treffer',
      one: '1 Treffer',
    );
    return '$_temp0';
  }

  @override
  String hitOf(int current, int total) {
    return 'Treffer $current von $total';
  }

  @override
  String get handwritingSearchAppOnly =>
      'Handschrift wird nur in der iPad-App erkannt – im Browser sind getippte Texte und Titel durchsuchbar.';

  @override
  String recognitionProgress(int done, int total) {
    return 'Handschrift wird gelesen … $done von $total Seiten';
  }

  @override
  String get recognitionDone => 'Alle Seiten sind durchsuchbar.';

  @override
  String get searchTitle => 'Suche';

  @override
  String get searchInfo =>
      'Handschrift, Text in PDFs und Bildern sowie getippte Textfelder werden auf dem Gerät erkannt und sind über die Suche auffindbar – ohne Internet.';

  @override
  String get backup => 'Datensicherung';

  @override
  String get backupInfo =>
      'Sichert alle Notizbücher, Ordner, PDFs und Bilder in einer ZIP-Datei. Auf dem iPad z. B. in der Dateien-App oder in iCloud Drive ablegen.';

  @override
  String get createBackup => 'Sichern';

  @override
  String get restoreBackup => 'Wiederherstellen';

  @override
  String get restoreConfirm =>
      'Notizbücher aus der Sicherung werden hinzugefügt. Vorhandene Notizbücher bleiben unverändert.';

  @override
  String restoreDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Notizbücher wiederhergestellt',
      one: '1 Notizbuch wiederhergestellt',
    );
    return '$_temp0';
  }

  @override
  String get restoreNothingNew =>
      'Alles aus der Sicherung ist schon vorhanden.';

  @override
  String get restoreFailed => 'Wiederherstellen fehlgeschlagen';

  @override
  String get notABackup => 'Diese Datei ist keine InkNotes-Sicherung.';

  @override
  String get backupFailed => 'Sicherung fehlgeschlagen';

  @override
  String get noBackupYet => 'Noch keine Sicherung erstellt';

  @override
  String lastBackup(String date) {
    return 'Letzte Sicherung: $date';
  }
}
