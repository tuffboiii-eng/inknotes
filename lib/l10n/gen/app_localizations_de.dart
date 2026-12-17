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

  @override
  String get addCustomSticker => 'Bild als Sticker';

  @override
  String get alignment => 'Ausrichtung';

  @override
  String get bookmarkPage => 'Lesezeichen setzen';

  @override
  String get removeBookmark => 'Lesezeichen entfernen';

  @override
  String get clearPage => 'Seite leeren';

  @override
  String get pageCleared => 'Seite geleert';

  @override
  String get configureToolbar => 'Werkzeugleiste anpassen';

  @override
  String get customColor => 'Eigene Farbe';

  @override
  String get erasePen => 'Stift & Formen';

  @override
  String get eraserObject => 'Objekt';

  @override
  String get eraserObjectHint =>
      'Entfernt beim Darüberwischen ganze Bilder, Textfelder, Formen und Sticker.';

  @override
  String get erases => 'Radiert';

  @override
  String get favoriteColors => 'Favoriten';

  @override
  String get recentColors => 'Zuletzt benutzt';

  @override
  String get removeFavoriteColor => 'Aus Favoriten entfernen';

  @override
  String get saveFavoriteColor => 'Als Favorit speichern';

  @override
  String get fill => 'Füllung';

  @override
  String get noFill => 'Ohne';

  @override
  String get outline => 'Kontur';

  @override
  String get fontSans => 'Klar';

  @override
  String get fontSerif => 'Serif';

  @override
  String get fontMono => 'Mono';

  @override
  String get fontRounded => 'Rund';

  @override
  String get holdToShape => 'Halten für saubere Form';

  @override
  String get italic => 'Kursiv';

  @override
  String get underline => 'Unterstrichen';

  @override
  String get keyboardShortcuts => 'Tastaturkürzel';

  @override
  String get laserHint =>
      'Zum Zeigen beim Präsentieren – die Spur verschwindet nach kurzer Zeit und wird nie gespeichert.';

  @override
  String get nextPage => 'Nächste Seite';

  @override
  String get previousPage => 'Vorherige Seite';

  @override
  String get noStickersYet => 'Noch keine Sticker hier.';

  @override
  String get notebookMenu => 'Notizbuch';

  @override
  String get opacity => 'Deckkraft';

  @override
  String get pageManagement => 'Seiten';

  @override
  String get pageOverview => 'Seitenübersicht';

  @override
  String get palette => 'Palette';

  @override
  String get penColors => 'Meine Farben';

  @override
  String get readOnly => 'Nur lesen';

  @override
  String get removeColorHint => 'Lange drücken zum Entfernen';

  @override
  String get rotatePage => 'Seite drehen';

  @override
  String get selectAll => 'Alles auswählen';

  @override
  String get shapeArrow => 'Pfeil';

  @override
  String get shapeAuto => 'Freihand erkennen';

  @override
  String get shapeAutoHint =>
      'Freihand zeichnen – die Form wird automatisch erkannt.';

  @override
  String get shapeDragHint =>
      'Auf der Seite aufziehen. Linien rasten bei 45° ein, ⇧ hält Proportionen.';

  @override
  String get shapeRoundedRect => 'Abgerundet';

  @override
  String get stickerCustom => 'Eigene';

  @override
  String get stickerDeco => 'Deko';

  @override
  String get stickerFaces => 'Gesichter';

  @override
  String get stickerMarks => 'Markierungen';

  @override
  String get stickerNotes => 'Notizzettel';

  @override
  String get stickersRecent => 'Zuletzt';

  @override
  String get stickerHint => 'Antippen fügt ein · lange drücken = Favorit';

  @override
  String get straightLine => 'Gerade Linien';

  @override
  String get style => 'Stil';

  @override
  String get textBackground => 'Hintergrund';

  @override
  String get textToolHint => 'Auf die Seite tippen, um ein Textfeld anzulegen.';

  @override
  String get toolElements => 'Sticker';

  @override
  String get toolHand => 'Hand (nur verschieben)';

  @override
  String get toolLaser => 'Laserpointer';

  @override
  String get rotate => 'Drehen';

  @override
  String get crop => 'Zuschneiden';

  @override
  String get resetCrop => 'Zurücksetzen';

  @override
  String get fillColor => 'Füllung';

  @override
  String get templateSmallGrid => 'Kleine Karos';

  @override
  String get templateLargeGrid => 'Große Karos';

  @override
  String get templateWideRuled => 'Weit liniert';

  @override
  String get outlineThickness => 'Konturstärke';

  @override
  String get penCategory => 'Stifte';

  @override
  String get allColors => 'Alle Farben';

  @override
  String get scribbleErase => 'Wegkritzeln löscht';

  @override
  String get customize => 'Anpassen';

  @override
  String get preview => 'Vorschau';

  @override
  String get headerColor => 'Kopfleiste';

  @override
  String get notepadColor => 'Notizblock-Papier';

  @override
  String get accentColor => 'Akzentfarbe';

  @override
  String get workspaceColor => 'Arbeitsfläche';

  @override
  String get subBarColor => 'Werkzeugleiste';

  @override
  String get resetColors => 'Farben zurücksetzen';

  @override
  String get scanDocument => 'Dokument scannen';

  @override
  String get scanStarting => 'Kamera wird gestartet …';

  @override
  String get scanHintPoint => 'Richte die Kamera auf ein Arbeitsblatt';

  @override
  String get scanHintHold => 'Ruhig halten …';

  @override
  String get scanHintCloser => 'Näher heran';

  @override
  String get scanHintDark => 'Mehr Licht nötig';

  @override
  String get scanHintReady => 'Bereit – Auslöser tippen';

  @override
  String get scanHintCapturing => 'Wird aufgenommen …';

  @override
  String get scanProcessing => 'Wird verarbeitet …';

  @override
  String get scanAuto => 'Auto';

  @override
  String get scanManual => 'Manuell';

  @override
  String get scanAutoCaptureOn => 'Automatische Aufnahme: an';

  @override
  String get scanAutoCaptureOff => 'Automatische Aufnahme: aus';

  @override
  String get scanFlash => 'Licht';

  @override
  String get scanSwitchCamera => 'Kamera wechseln';

  @override
  String get scanImport => 'Foto importieren';

  @override
  String get scanShutter => 'Aufnehmen';

  @override
  String get scanClose => 'Scanner schließen';

  @override
  String get scanReview => 'Scans prüfen';

  @override
  String get scanMore => 'Weitere scannen';

  @override
  String get scanRetake => 'Neu aufnehmen';

  @override
  String get scanCrop => 'Zuschneiden';

  @override
  String get scanCropHint => 'Ziehe die Ecken auf die Ecken des Blatts';

  @override
  String get scanRotateLeft => 'Links drehen';

  @override
  String get scanRotateRight => 'Rechts drehen';

  @override
  String get scanDelete => 'Löschen';

  @override
  String get scanFilterAuto => 'Auto';

  @override
  String get scanFilterColor => 'Farbe';

  @override
  String get scanFilterGray => 'Graustufen';

  @override
  String get scanFilterBW => 'Schwarzweiß';

  @override
  String get scanFilterOriginal => 'Original';

  @override
  String get scanCornersAuto => 'Automatisch';

  @override
  String get scanCornersFull => 'Ganzes Bild';

  @override
  String get scanNotDetected =>
      'Kein Blatt erkannt – über „Zuschneiden“ anpassen';

  @override
  String get scanErrDenied =>
      'Kein Zugriff auf die Kamera. Erlaube den Kamerazugriff für diese Seite (Safari: „aA“ in der Adressleiste → Website-Einstellungen → Kamera) und versuche es erneut.';

  @override
  String get scanErrNotFound => 'Keine Kamera gefunden.';

  @override
  String get scanErrInUse =>
      'Die Kamera wird gerade von einer anderen App oder einem anderen Tab benutzt.';

  @override
  String get scanErrUnsupported =>
      'Die Kamera lässt sich hier nicht öffnen. Die Seite muss über HTTPS geöffnet sein, und der Browser muss Kamerazugriff unterstützen.';

  @override
  String get scanErrUnknown => 'Die Kamera konnte nicht gestartet werden.';

  @override
  String get scanTryAgain => 'Erneut versuchen';

  @override
  String get scanCaptureFailed => 'Die Aufnahme ist fehlgeschlagen.';

  @override
  String get scanDiscardTitle => 'Scans verwerfen?';

  @override
  String get scanDiscard => 'Verwerfen';

  @override
  String get scanInserting => 'Scans werden eingefügt …';

  @override
  String get scanInsertFailed => 'Die Scans konnten nicht eingefügt werden.';

  @override
  String scanPageOf(int index, int count) {
    return 'Seite $index von $count';
  }

  @override
  String scanSaveCount(int count) {
    return 'Sichern ($count)';
  }

  @override
  String scanDiscardBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Die $count gescannten Seiten gehen verloren.',
      one: 'Die gescannte Seite geht verloren.',
    );
    return '$_temp0';
  }

  @override
  String get scanHintNext => 'Erfasst – nächste Seite hinlegen oder auslösen';

  @override
  String get scanFilterInk => 'Nur Schrift';

  @override
  String get scannerSettings => 'Dokumentenscanner';

  @override
  String get scanUseSystem => 'Apple-Scanner verwenden';

  @override
  String get scanUseSystemHint =>
      'Beste Bildqualität mit der vollen Kamera. Aus: eigener Scanner mit blauem Rahmen.';

  @override
  String get eraserAllHint =>
      'Radiert alles, was er berührt: Striche nur an der berührten Stelle, Textmarker, Formen, Texte, Bilder und Sticker.';

  @override
  String get toolAccessories => 'Zubehör';

  @override
  String get accCustomize => 'Anpassen';

  @override
  String get accCustomizeHint =>
      'Zubehör als eigenen Knopf in die Werkzeugleiste legen oder wieder entfernen.';

  @override
  String get accAdd => 'Hinzufügen';

  @override
  String get accRemove => 'Entfernen';

  @override
  String get accRuler => 'Lineal';

  @override
  String get accRulerHint => 'Gerade Linien ziehen';

  @override
  String get accZoom => 'Zoom-Ansicht';

  @override
  String get accZoomHint => 'Groß schreiben, klein einfügen';

  @override
  String get accRecorder => 'Aufnahme';

  @override
  String get accRecorderHint => 'Audio aufnehmen';

  @override
  String get accTimer => 'Zeitmesser';

  @override
  String get accTimerHint => 'Timer und Stoppuhr';

  @override
  String get timerCountdown => 'Timer';

  @override
  String get timerStopwatch => 'Stoppuhr';

  @override
  String get timerDone => 'Zeit ist um!';

  @override
  String get timerStart => 'Start';

  @override
  String get timerPause => 'Pause';

  @override
  String get timerReset => 'Zurücksetzen';

  @override
  String get recHint => 'Tippe auf den Knopf zum Aufnehmen';

  @override
  String get recRunning => 'Aufnahme läuft …';

  @override
  String get recPaused => 'Pausiert';

  @override
  String get recPause => 'Pausieren';

  @override
  String get recResume => 'Fortsetzen';

  @override
  String get recNoPermission =>
      'Kein Zugriff aufs Mikrofon – bitte in den Einstellungen erlauben.';

  @override
  String get recEmpty => 'Noch keine Aufnahmen in diesem Notizbuch.';

  @override
  String recName(int n) {
    return 'Aufnahme $n';
  }

  @override
  String get zoomSmaller => 'Größerer Ausschnitt';

  @override
  String get zoomLarger => 'Kleinerer Ausschnitt';

  @override
  String get zoomBack => 'Zurück';

  @override
  String get zoomForward => 'Weiter';

  @override
  String get zoomNewLine => 'Zeile';

  @override
  String get zoomAuto => 'Auto';
}
