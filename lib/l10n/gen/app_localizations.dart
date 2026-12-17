import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In de, this message translates to:
  /// **'InkNotes'**
  String get appTitle;

  /// No description provided for @documents.
  ///
  /// In de, this message translates to:
  /// **'Dokumente'**
  String get documents;

  /// No description provided for @favorites.
  ///
  /// In de, this message translates to:
  /// **'Favoriten'**
  String get favorites;

  /// No description provided for @trash.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb'**
  String get trash;

  /// No description provided for @settings.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get settings;

  /// No description provided for @folders.
  ///
  /// In de, this message translates to:
  /// **'Ordner'**
  String get folders;

  /// No description provided for @search.
  ///
  /// In de, this message translates to:
  /// **'Suchen'**
  String get search;

  /// No description provided for @searchHint.
  ///
  /// In de, this message translates to:
  /// **'Titel und Notizen durchsuchen'**
  String get searchHint;

  /// No description provided for @newItem.
  ///
  /// In de, this message translates to:
  /// **'Neu'**
  String get newItem;

  /// No description provided for @newNotebook.
  ///
  /// In de, this message translates to:
  /// **'Notizbuch'**
  String get newNotebook;

  /// No description provided for @newFolder.
  ///
  /// In de, this message translates to:
  /// **'Ordner'**
  String get newFolder;

  /// No description provided for @importPdf.
  ///
  /// In de, this message translates to:
  /// **'PDF importieren'**
  String get importPdf;

  /// No description provided for @importPdfSoon.
  ///
  /// In de, this message translates to:
  /// **'PDF-Import folgt in Phase 3.'**
  String get importPdfSoon;

  /// No description provided for @createNotebookTitle.
  ///
  /// In de, this message translates to:
  /// **'Neues Notizbuch'**
  String get createNotebookTitle;

  /// No description provided for @createFolderTitle.
  ///
  /// In de, this message translates to:
  /// **'Neuer Ordner'**
  String get createFolderTitle;

  /// No description provided for @untitledNotebook.
  ///
  /// In de, this message translates to:
  /// **'Unbenanntes Notizbuch'**
  String get untitledNotebook;

  /// No description provided for @untitledFolder.
  ///
  /// In de, this message translates to:
  /// **'Neuer Ordner'**
  String get untitledFolder;

  /// No description provided for @title.
  ///
  /// In de, this message translates to:
  /// **'Titel'**
  String get title;

  /// No description provided for @name.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @cover.
  ///
  /// In de, this message translates to:
  /// **'Cover'**
  String get cover;

  /// No description provided for @paper.
  ///
  /// In de, this message translates to:
  /// **'Papier'**
  String get paper;

  /// No description provided for @paperColor.
  ///
  /// In de, this message translates to:
  /// **'Papierfarbe'**
  String get paperColor;

  /// No description provided for @format.
  ///
  /// In de, this message translates to:
  /// **'Format'**
  String get format;

  /// No description provided for @create.
  ///
  /// In de, this message translates to:
  /// **'Erstellen'**
  String get create;

  /// No description provided for @cancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get cancel;

  /// No description provided for @done.
  ///
  /// In de, this message translates to:
  /// **'Fertig'**
  String get done;

  /// No description provided for @save.
  ///
  /// In de, this message translates to:
  /// **'Sichern'**
  String get save;

  /// No description provided for @ok.
  ///
  /// In de, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @open.
  ///
  /// In de, this message translates to:
  /// **'Öffnen'**
  String get open;

  /// No description provided for @rename.
  ///
  /// In de, this message translates to:
  /// **'Umbenennen'**
  String get rename;

  /// No description provided for @move.
  ///
  /// In de, this message translates to:
  /// **'Bewegen'**
  String get move;

  /// No description provided for @moveTo.
  ///
  /// In de, this message translates to:
  /// **'Bewegen nach …'**
  String get moveTo;

  /// No description provided for @duplicate.
  ///
  /// In de, this message translates to:
  /// **'Duplizieren'**
  String get duplicate;

  /// No description provided for @copySuffix.
  ///
  /// In de, this message translates to:
  /// **'(Kopie)'**
  String get copySuffix;

  /// No description provided for @changeCover.
  ///
  /// In de, this message translates to:
  /// **'Cover ändern'**
  String get changeCover;

  /// No description provided for @changeColor.
  ///
  /// In de, this message translates to:
  /// **'Farbe ändern'**
  String get changeColor;

  /// No description provided for @addFavorite.
  ///
  /// In de, this message translates to:
  /// **'Zu Favoriten'**
  String get addFavorite;

  /// No description provided for @removeFavorite.
  ///
  /// In de, this message translates to:
  /// **'Aus Favoriten entfernen'**
  String get removeFavorite;

  /// No description provided for @moveToTrash.
  ///
  /// In de, this message translates to:
  /// **'In den Papierkorb'**
  String get moveToTrash;

  /// No description provided for @restore.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellen'**
  String get restore;

  /// No description provided for @deletePermanently.
  ///
  /// In de, this message translates to:
  /// **'Endgültig löschen'**
  String get deletePermanently;

  /// No description provided for @emptyTrash.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb leeren'**
  String get emptyTrash;

  /// No description provided for @emptyTrashConfirm.
  ///
  /// In de, this message translates to:
  /// **'Alle Objekte im Papierkorb werden endgültig gelöscht. Dies kann nicht widerrufen werden.'**
  String get emptyTrashConfirm;

  /// No description provided for @deleteConfirm.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ wird endgültig gelöscht. Dies kann nicht widerrufen werden.'**
  String deleteConfirm(String name);

  /// No description provided for @trashInfo.
  ///
  /// In de, this message translates to:
  /// **'Objekte werden nach 30 Tagen automatisch gelöscht.'**
  String get trashInfo;

  /// No description provided for @trashEmpty.
  ///
  /// In de, this message translates to:
  /// **'Der Papierkorb ist leer'**
  String get trashEmpty;

  /// No description provided for @noFavorites.
  ///
  /// In de, this message translates to:
  /// **'Keine Favoriten'**
  String get noFavorites;

  /// No description provided for @noFavoritesHint.
  ///
  /// In de, this message translates to:
  /// **'Markiere Notizbücher oder Ordner mit dem Stern, um sie hier zu sehen.'**
  String get noFavoritesHint;

  /// No description provided for @emptyFolder.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Dokumente'**
  String get emptyFolder;

  /// No description provided for @emptyFolderHint.
  ///
  /// In de, this message translates to:
  /// **'Tippe auf „Neu“, um ein Notizbuch oder einen Ordner zu erstellen.'**
  String get emptyFolderHint;

  /// No description provided for @noResults.
  ///
  /// In de, this message translates to:
  /// **'Keine Treffer'**
  String get noResults;

  /// No description provided for @select.
  ///
  /// In de, this message translates to:
  /// **'Auswählen'**
  String get select;

  /// No description provided for @selectedCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =0{Objekte auswählen} =1{1 Objekt ausgewählt} other{{count} Objekte ausgewählt}}'**
  String selectedCount(int count);

  /// No description provided for @itemCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =0{Leer} =1{1 Objekt} other{{count} Objekte}}'**
  String itemCount(int count);

  /// No description provided for @pageCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Seite} other{{count} Seiten}}'**
  String pageCount(int count);

  /// No description provided for @sortBy.
  ///
  /// In de, this message translates to:
  /// **'Sortieren nach'**
  String get sortBy;

  /// No description provided for @sortModified.
  ///
  /// In de, this message translates to:
  /// **'Änderungsdatum'**
  String get sortModified;

  /// No description provided for @sortCreated.
  ///
  /// In de, this message translates to:
  /// **'Erstellungsdatum'**
  String get sortCreated;

  /// No description provided for @sortTitle.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get sortTitle;

  /// No description provided for @topLevel.
  ///
  /// In de, this message translates to:
  /// **'Dokumente (oberste Ebene)'**
  String get topLevel;

  /// No description provided for @movedTo.
  ///
  /// In de, this message translates to:
  /// **'Nach „{name}“ bewegt'**
  String movedTo(String name);

  /// No description provided for @movedToTrash.
  ///
  /// In de, this message translates to:
  /// **'In den Papierkorb gelegt'**
  String get movedToTrash;

  /// No description provided for @undo.
  ///
  /// In de, this message translates to:
  /// **'Widerrufen'**
  String get undo;

  /// No description provided for @appearance.
  ///
  /// In de, this message translates to:
  /// **'Darstellung'**
  String get appearance;

  /// No description provided for @themeSystem.
  ///
  /// In de, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In de, this message translates to:
  /// **'Hell'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In de, this message translates to:
  /// **'Dunkel'**
  String get themeDark;

  /// No description provided for @language.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In de, this message translates to:
  /// **'Systemsprache'**
  String get languageSystem;

  /// No description provided for @about.
  ///
  /// In de, this message translates to:
  /// **'Über'**
  String get about;

  /// No description provided for @aboutText.
  ///
  /// In de, this message translates to:
  /// **'Kostenlose, lokale Notiz-App. Keine Werbung, keine Abos, keine Cloud – deine Notizen bleiben auf diesem Gerät.'**
  String get aboutText;

  /// No description provided for @version.
  ///
  /// In de, this message translates to:
  /// **'Version'**
  String get version;

  /// No description provided for @templateBlank.
  ///
  /// In de, this message translates to:
  /// **'Leer'**
  String get templateBlank;

  /// No description provided for @templateLined.
  ///
  /// In de, this message translates to:
  /// **'Liniert'**
  String get templateLined;

  /// No description provided for @templateGrid.
  ///
  /// In de, this message translates to:
  /// **'Kariert'**
  String get templateGrid;

  /// No description provided for @templateDotted.
  ///
  /// In de, this message translates to:
  /// **'Gepunktet'**
  String get templateDotted;

  /// No description provided for @templatePlanner.
  ///
  /// In de, this message translates to:
  /// **'Planer'**
  String get templatePlanner;

  /// No description provided for @formatA4Portrait.
  ///
  /// In de, this message translates to:
  /// **'A4 Hochformat'**
  String get formatA4Portrait;

  /// No description provided for @formatA4Landscape.
  ///
  /// In de, this message translates to:
  /// **'A4 Querformat'**
  String get formatA4Landscape;

  /// No description provided for @formatLetter.
  ///
  /// In de, this message translates to:
  /// **'US Letter'**
  String get formatLetter;

  /// No description provided for @formatA5.
  ///
  /// In de, this message translates to:
  /// **'A5'**
  String get formatA5;

  /// No description provided for @editorComingSoon.
  ///
  /// In de, this message translates to:
  /// **'Stifte, Radierer und Werkzeuge folgen in Phase 2.'**
  String get editorComingSoon;

  /// No description provided for @today.
  ///
  /// In de, this message translates to:
  /// **'Heute'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In de, this message translates to:
  /// **'Gestern'**
  String get yesterday;

  /// No description provided for @back.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get back;

  /// No description provided for @plannerWeek.
  ///
  /// In de, this message translates to:
  /// **'Woche'**
  String get plannerWeek;

  /// No description provided for @plannerNotes.
  ///
  /// In de, this message translates to:
  /// **'Notizen'**
  String get plannerNotes;

  /// No description provided for @addPage.
  ///
  /// In de, this message translates to:
  /// **'Seite hinzufügen'**
  String get addPage;

  /// No description provided for @redo.
  ///
  /// In de, this message translates to:
  /// **'Wiederholen'**
  String get redo;

  /// No description provided for @toolPen.
  ///
  /// In de, this message translates to:
  /// **'Stift'**
  String get toolPen;

  /// No description provided for @toolHighlighter.
  ///
  /// In de, this message translates to:
  /// **'Textmarker'**
  String get toolHighlighter;

  /// No description provided for @toolEraser.
  ///
  /// In de, this message translates to:
  /// **'Radierer'**
  String get toolEraser;

  /// No description provided for @toolLasso.
  ///
  /// In de, this message translates to:
  /// **'Lasso'**
  String get toolLasso;

  /// No description provided for @toolShapes.
  ///
  /// In de, this message translates to:
  /// **'Formen'**
  String get toolShapes;

  /// No description provided for @toolText.
  ///
  /// In de, this message translates to:
  /// **'Text'**
  String get toolText;

  /// No description provided for @toolImage.
  ///
  /// In de, this message translates to:
  /// **'Bild'**
  String get toolImage;

  /// No description provided for @comingLater.
  ///
  /// In de, this message translates to:
  /// **'Kommt in einer späteren Phase'**
  String get comingLater;

  /// No description provided for @penFountain.
  ///
  /// In de, this message translates to:
  /// **'Füller'**
  String get penFountain;

  /// No description provided for @penBallpoint.
  ///
  /// In de, this message translates to:
  /// **'Kugelschreiber'**
  String get penBallpoint;

  /// No description provided for @penPencil.
  ///
  /// In de, this message translates to:
  /// **'Bleistift'**
  String get penPencil;

  /// No description provided for @penBrush.
  ///
  /// In de, this message translates to:
  /// **'Pinsel'**
  String get penBrush;

  /// No description provided for @eraserStroke.
  ///
  /// In de, this message translates to:
  /// **'Ganze Striche'**
  String get eraserStroke;

  /// No description provided for @eraserArea.
  ///
  /// In de, this message translates to:
  /// **'Bereich'**
  String get eraserArea;

  /// No description provided for @fingerDrawing.
  ///
  /// In de, this message translates to:
  /// **'Mit Finger zeichnen'**
  String get fingerDrawing;

  /// No description provided for @fingerDrawingHint.
  ///
  /// In de, this message translates to:
  /// **'Aus: Finger scrollen und zoomen, nur der Stift schreibt.'**
  String get fingerDrawingHint;

  /// No description provided for @pageOf.
  ///
  /// In de, this message translates to:
  /// **'{current} von {total}'**
  String pageOf(int current, int total);

  /// No description provided for @hideToolbar.
  ///
  /// In de, this message translates to:
  /// **'Werkzeuge ausblenden'**
  String get hideToolbar;

  /// No description provided for @showToolbar.
  ///
  /// In de, this message translates to:
  /// **'Werkzeuge einblenden'**
  String get showToolbar;

  /// No description provided for @chooseColor.
  ///
  /// In de, this message translates to:
  /// **'Farbe wählen'**
  String get chooseColor;

  /// No description provided for @addColor.
  ///
  /// In de, this message translates to:
  /// **'Farbe hinzufügen'**
  String get addColor;

  /// No description provided for @removeColor.
  ///
  /// In de, this message translates to:
  /// **'Farbe entfernen'**
  String get removeColor;

  /// No description provided for @thickness.
  ///
  /// In de, this message translates to:
  /// **'Stärke'**
  String get thickness;

  /// No description provided for @fitPage.
  ///
  /// In de, this message translates to:
  /// **'Auf Seite einpassen'**
  String get fitPage;

  /// No description provided for @gesturesHint.
  ///
  /// In de, this message translates to:
  /// **'2 Finger tippen = Widerrufen · 3 Finger = Wiederholen'**
  String get gesturesHint;

  /// No description provided for @importingPdf.
  ///
  /// In de, this message translates to:
  /// **'PDF wird importiert …'**
  String get importingPdf;

  /// No description provided for @pdfImportFailed.
  ///
  /// In de, this message translates to:
  /// **'Das PDF konnte nicht geöffnet werden.'**
  String get pdfImportFailed;

  /// No description provided for @pages.
  ///
  /// In de, this message translates to:
  /// **'Seiten'**
  String get pages;

  /// No description provided for @insertPageBefore.
  ///
  /// In de, this message translates to:
  /// **'Seite davor einfügen'**
  String get insertPageBefore;

  /// No description provided for @insertPageAfter.
  ///
  /// In de, this message translates to:
  /// **'Seite danach einfügen'**
  String get insertPageAfter;

  /// No description provided for @duplicatePage.
  ///
  /// In de, this message translates to:
  /// **'Seite duplizieren'**
  String get duplicatePage;

  /// No description provided for @deletePage.
  ///
  /// In de, this message translates to:
  /// **'Seite löschen'**
  String get deletePage;

  /// No description provided for @pageDeleted.
  ///
  /// In de, this message translates to:
  /// **'Seite gelöscht'**
  String get pageDeleted;

  /// No description provided for @lastPageCannotDelete.
  ///
  /// In de, this message translates to:
  /// **'Die letzte Seite kann nicht gelöscht werden.'**
  String get lastPageCannotDelete;

  /// No description provided for @changeTemplate.
  ///
  /// In de, this message translates to:
  /// **'Vorlage ändern'**
  String get changeTemplate;

  /// No description provided for @applyToAllPages.
  ///
  /// In de, this message translates to:
  /// **'Auf alle Seiten anwenden'**
  String get applyToAllPages;

  /// No description provided for @thisPage.
  ///
  /// In de, this message translates to:
  /// **'Diese Seite'**
  String get thisPage;

  /// No description provided for @allPages.
  ///
  /// In de, this message translates to:
  /// **'Alle Seiten'**
  String get allPages;

  /// No description provided for @sharePdf.
  ///
  /// In de, this message translates to:
  /// **'Als PDF teilen'**
  String get sharePdf;

  /// No description provided for @sharePagePng.
  ///
  /// In de, this message translates to:
  /// **'Seite als Bild teilen'**
  String get sharePagePng;

  /// No description provided for @exporting.
  ///
  /// In de, this message translates to:
  /// **'Wird exportiert …'**
  String get exporting;

  /// No description provided for @exportFailed.
  ///
  /// In de, this message translates to:
  /// **'Export fehlgeschlagen.'**
  String get exportFailed;

  /// No description provided for @share.
  ///
  /// In de, this message translates to:
  /// **'Teilen'**
  String get share;

  /// No description provided for @library.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek'**
  String get library;

  /// No description provided for @closeTab.
  ///
  /// In de, this message translates to:
  /// **'Tab schließen'**
  String get closeTab;

  /// No description provided for @insertPdf.
  ///
  /// In de, this message translates to:
  /// **'PDF einfügen'**
  String get insertPdf;

  /// No description provided for @pageNumber.
  ///
  /// In de, this message translates to:
  /// **'Seite {n}'**
  String pageNumber(int n);

  /// No description provided for @showPages.
  ///
  /// In de, this message translates to:
  /// **'Seiten anzeigen'**
  String get showPages;

  /// No description provided for @pdfPage.
  ///
  /// In de, this message translates to:
  /// **'PDF-Seite'**
  String get pdfPage;

  /// No description provided for @apply.
  ///
  /// In de, this message translates to:
  /// **'Anwenden'**
  String get apply;

  /// No description provided for @templateCornell.
  ///
  /// In de, this message translates to:
  /// **'Cornell'**
  String get templateCornell;

  /// No description provided for @templateLegalPad.
  ///
  /// In de, this message translates to:
  /// **'Notizblock'**
  String get templateLegalPad;

  /// No description provided for @templateTodo.
  ///
  /// In de, this message translates to:
  /// **'To-dos'**
  String get templateTodo;

  /// No description provided for @templateMonthly.
  ///
  /// In de, this message translates to:
  /// **'Monatsplaner'**
  String get templateMonthly;

  /// No description provided for @templateMusic.
  ///
  /// In de, this message translates to:
  /// **'Notenpapier'**
  String get templateMusic;

  /// No description provided for @templateCover.
  ///
  /// In de, this message translates to:
  /// **'Titelseite'**
  String get templateCover;

  /// No description provided for @plannerMonth.
  ///
  /// In de, this message translates to:
  /// **'Monat'**
  String get plannerMonth;

  /// No description provided for @plannerTodo.
  ///
  /// In de, this message translates to:
  /// **'To-do'**
  String get plannerTodo;

  /// No description provided for @plannerSummary.
  ///
  /// In de, this message translates to:
  /// **'Zusammenfassung'**
  String get plannerSummary;

  /// No description provided for @groupBasic.
  ///
  /// In de, this message translates to:
  /// **'Klassisch'**
  String get groupBasic;

  /// No description provided for @groupPlanning.
  ///
  /// In de, this message translates to:
  /// **'Planung'**
  String get groupPlanning;

  /// No description provided for @groupMusic.
  ///
  /// In de, this message translates to:
  /// **'Musik'**
  String get groupMusic;

  /// No description provided for @paperTemplates.
  ///
  /// In de, this message translates to:
  /// **'Papier-Vorlagen'**
  String get paperTemplates;

  /// No description provided for @covers.
  ///
  /// In de, this message translates to:
  /// **'Umschläge'**
  String get covers;

  /// No description provided for @colorWhite.
  ///
  /// In de, this message translates to:
  /// **'Weiß'**
  String get colorWhite;

  /// No description provided for @colorCream.
  ///
  /// In de, this message translates to:
  /// **'Creme'**
  String get colorCream;

  /// No description provided for @colorYellow.
  ///
  /// In de, this message translates to:
  /// **'Gelb'**
  String get colorYellow;

  /// No description provided for @colorGray.
  ///
  /// In de, this message translates to:
  /// **'Grau'**
  String get colorGray;

  /// No description provided for @colorDark.
  ///
  /// In de, this message translates to:
  /// **'Dunkel'**
  String get colorDark;

  /// No description provided for @size.
  ///
  /// In de, this message translates to:
  /// **'Größe'**
  String get size;

  /// No description provided for @titleLabel.
  ///
  /// In de, this message translates to:
  /// **'Titel'**
  String get titleLabel;

  /// No description provided for @coverToggle.
  ///
  /// In de, this message translates to:
  /// **'Umschlag'**
  String get coverToggle;

  /// No description provided for @coverToggleHint.
  ///
  /// In de, this message translates to:
  /// **'Das Cover wird als erste Seite eingefügt.'**
  String get coverToggleHint;

  /// No description provided for @portrait.
  ///
  /// In de, this message translates to:
  /// **'Hochformat'**
  String get portrait;

  /// No description provided for @landscape.
  ///
  /// In de, this message translates to:
  /// **'Querformat'**
  String get landscape;

  /// No description provided for @importItem.
  ///
  /// In de, this message translates to:
  /// **'Importieren'**
  String get importItem;

  /// No description provided for @imageItem.
  ///
  /// In de, this message translates to:
  /// **'Bild'**
  String get imageItem;

  /// No description provided for @newDocument.
  ///
  /// In de, this message translates to:
  /// **'Neu'**
  String get newDocument;

  /// No description provided for @moreItems.
  ///
  /// In de, this message translates to:
  /// **'Mehr'**
  String get moreItems;

  /// No description provided for @quickNote.
  ///
  /// In de, this message translates to:
  /// **'Schnellnotiz'**
  String get quickNote;

  /// No description provided for @close.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get close;

  /// No description provided for @coverToggleOff.
  ///
  /// In de, this message translates to:
  /// **'Ohne Deckblatt'**
  String get coverToggleOff;

  /// No description provided for @lassoHint.
  ///
  /// In de, this message translates to:
  /// **'Inhalte umkreisen, um sie auszuwählen'**
  String get lassoHint;

  /// No description provided for @paste.
  ///
  /// In de, this message translates to:
  /// **'Einfügen'**
  String get paste;

  /// No description provided for @bold.
  ///
  /// In de, this message translates to:
  /// **'Fett'**
  String get bold;

  /// No description provided for @copy.
  ///
  /// In de, this message translates to:
  /// **'Kopieren'**
  String get copy;

  /// No description provided for @cut.
  ///
  /// In de, this message translates to:
  /// **'Ausschneiden'**
  String get cut;

  /// No description provided for @delete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get delete;

  /// No description provided for @color.
  ///
  /// In de, this message translates to:
  /// **'Farbe'**
  String get color;

  /// No description provided for @editText.
  ///
  /// In de, this message translates to:
  /// **'Bearbeiten'**
  String get editText;

  /// No description provided for @insertImage.
  ///
  /// In de, this message translates to:
  /// **'Bild einfügen'**
  String get insertImage;

  /// No description provided for @imageInsertFailed.
  ///
  /// In de, this message translates to:
  /// **'Das Bild konnte nicht eingefügt werden.'**
  String get imageInsertFailed;

  /// No description provided for @shapeLine.
  ///
  /// In de, this message translates to:
  /// **'Linie'**
  String get shapeLine;

  /// No description provided for @shapeTriangle.
  ///
  /// In de, this message translates to:
  /// **'Dreieck'**
  String get shapeTriangle;

  /// No description provided for @shapeRectangle.
  ///
  /// In de, this message translates to:
  /// **'Rechteck'**
  String get shapeRectangle;

  /// No description provided for @shapePolygon.
  ///
  /// In de, this message translates to:
  /// **'Vieleck'**
  String get shapePolygon;

  /// No description provided for @shapeEllipse.
  ///
  /// In de, this message translates to:
  /// **'Ellipse'**
  String get shapeEllipse;

  /// No description provided for @textPlaceholder.
  ///
  /// In de, this message translates to:
  /// **'Text eingeben'**
  String get textPlaceholder;

  /// No description provided for @inNotes.
  ///
  /// In de, this message translates to:
  /// **'In Notizen'**
  String get inNotes;

  /// No description provided for @searchInNotebook.
  ///
  /// In de, this message translates to:
  /// **'Im Notizbuch suchen'**
  String get searchInNotebook;

  /// No description provided for @searching.
  ///
  /// In de, this message translates to:
  /// **'Suche …'**
  String get searching;

  /// No description provided for @hitCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Treffer} other{{count} Treffer}}'**
  String hitCount(int count);

  /// No description provided for @hitOf.
  ///
  /// In de, this message translates to:
  /// **'Treffer {current} von {total}'**
  String hitOf(int current, int total);

  /// No description provided for @handwritingSearchAppOnly.
  ///
  /// In de, this message translates to:
  /// **'Handschrift wird nur in der iPad-App erkannt – im Browser sind getippte Texte und Titel durchsuchbar.'**
  String get handwritingSearchAppOnly;

  /// No description provided for @recognitionProgress.
  ///
  /// In de, this message translates to:
  /// **'Handschrift wird gelesen … {done} von {total} Seiten'**
  String recognitionProgress(int done, int total);

  /// No description provided for @recognitionDone.
  ///
  /// In de, this message translates to:
  /// **'Alle Seiten sind durchsuchbar.'**
  String get recognitionDone;

  /// No description provided for @searchTitle.
  ///
  /// In de, this message translates to:
  /// **'Suche'**
  String get searchTitle;

  /// No description provided for @searchInfo.
  ///
  /// In de, this message translates to:
  /// **'Handschrift, Text in PDFs und Bildern sowie getippte Textfelder werden auf dem Gerät erkannt und sind über die Suche auffindbar – ohne Internet.'**
  String get searchInfo;

  /// No description provided for @backup.
  ///
  /// In de, this message translates to:
  /// **'Datensicherung'**
  String get backup;

  /// No description provided for @backupInfo.
  ///
  /// In de, this message translates to:
  /// **'Sichert alle Notizbücher, Ordner, PDFs und Bilder in einer ZIP-Datei. Auf dem iPad z. B. in der Dateien-App oder in iCloud Drive ablegen.'**
  String get backupInfo;

  /// No description provided for @createBackup.
  ///
  /// In de, this message translates to:
  /// **'Sichern'**
  String get createBackup;

  /// No description provided for @restoreBackup.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellen'**
  String get restoreBackup;

  /// No description provided for @restoreConfirm.
  ///
  /// In de, this message translates to:
  /// **'Notizbücher aus der Sicherung werden hinzugefügt. Vorhandene Notizbücher bleiben unverändert.'**
  String get restoreConfirm;

  /// No description provided for @restoreDone.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Notizbuch wiederhergestellt} other{{count} Notizbücher wiederhergestellt}}'**
  String restoreDone(int count);

  /// No description provided for @restoreNothingNew.
  ///
  /// In de, this message translates to:
  /// **'Alles aus der Sicherung ist schon vorhanden.'**
  String get restoreNothingNew;

  /// No description provided for @restoreFailed.
  ///
  /// In de, this message translates to:
  /// **'Wiederherstellen fehlgeschlagen'**
  String get restoreFailed;

  /// No description provided for @notABackup.
  ///
  /// In de, this message translates to:
  /// **'Diese Datei ist keine InkNotes-Sicherung.'**
  String get notABackup;

  /// No description provided for @backupFailed.
  ///
  /// In de, this message translates to:
  /// **'Sicherung fehlgeschlagen'**
  String get backupFailed;

  /// No description provided for @noBackupYet.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Sicherung erstellt'**
  String get noBackupYet;

  /// No description provided for @lastBackup.
  ///
  /// In de, this message translates to:
  /// **'Letzte Sicherung: {date}'**
  String lastBackup(String date);

  /// No description provided for @addCustomSticker.
  ///
  /// In de, this message translates to:
  /// **'Bild als Sticker'**
  String get addCustomSticker;

  /// No description provided for @alignment.
  ///
  /// In de, this message translates to:
  /// **'Ausrichtung'**
  String get alignment;

  /// No description provided for @bookmarkPage.
  ///
  /// In de, this message translates to:
  /// **'Lesezeichen setzen'**
  String get bookmarkPage;

  /// No description provided for @removeBookmark.
  ///
  /// In de, this message translates to:
  /// **'Lesezeichen entfernen'**
  String get removeBookmark;

  /// No description provided for @clearPage.
  ///
  /// In de, this message translates to:
  /// **'Seite leeren'**
  String get clearPage;

  /// No description provided for @pageCleared.
  ///
  /// In de, this message translates to:
  /// **'Seite geleert'**
  String get pageCleared;

  /// No description provided for @configureToolbar.
  ///
  /// In de, this message translates to:
  /// **'Werkzeugleiste anpassen'**
  String get configureToolbar;

  /// No description provided for @customColor.
  ///
  /// In de, this message translates to:
  /// **'Eigene Farbe'**
  String get customColor;

  /// No description provided for @erasePen.
  ///
  /// In de, this message translates to:
  /// **'Stift & Formen'**
  String get erasePen;

  /// No description provided for @eraserObject.
  ///
  /// In de, this message translates to:
  /// **'Objekt'**
  String get eraserObject;

  /// No description provided for @eraserObjectHint.
  ///
  /// In de, this message translates to:
  /// **'Entfernt beim Darüberwischen ganze Bilder, Textfelder, Formen und Sticker.'**
  String get eraserObjectHint;

  /// No description provided for @erases.
  ///
  /// In de, this message translates to:
  /// **'Radiert'**
  String get erases;

  /// No description provided for @favoriteColors.
  ///
  /// In de, this message translates to:
  /// **'Favoriten'**
  String get favoriteColors;

  /// No description provided for @recentColors.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt benutzt'**
  String get recentColors;

  /// No description provided for @removeFavoriteColor.
  ///
  /// In de, this message translates to:
  /// **'Aus Favoriten entfernen'**
  String get removeFavoriteColor;

  /// No description provided for @saveFavoriteColor.
  ///
  /// In de, this message translates to:
  /// **'Als Favorit speichern'**
  String get saveFavoriteColor;

  /// No description provided for @fill.
  ///
  /// In de, this message translates to:
  /// **'Füllung'**
  String get fill;

  /// No description provided for @noFill.
  ///
  /// In de, this message translates to:
  /// **'Ohne'**
  String get noFill;

  /// No description provided for @outline.
  ///
  /// In de, this message translates to:
  /// **'Kontur'**
  String get outline;

  /// No description provided for @fontSans.
  ///
  /// In de, this message translates to:
  /// **'Klar'**
  String get fontSans;

  /// No description provided for @fontSerif.
  ///
  /// In de, this message translates to:
  /// **'Serif'**
  String get fontSerif;

  /// No description provided for @fontMono.
  ///
  /// In de, this message translates to:
  /// **'Mono'**
  String get fontMono;

  /// No description provided for @fontRounded.
  ///
  /// In de, this message translates to:
  /// **'Rund'**
  String get fontRounded;

  /// No description provided for @holdToShape.
  ///
  /// In de, this message translates to:
  /// **'Halten für saubere Form'**
  String get holdToShape;

  /// No description provided for @italic.
  ///
  /// In de, this message translates to:
  /// **'Kursiv'**
  String get italic;

  /// No description provided for @underline.
  ///
  /// In de, this message translates to:
  /// **'Unterstrichen'**
  String get underline;

  /// No description provided for @keyboardShortcuts.
  ///
  /// In de, this message translates to:
  /// **'Tastaturkürzel'**
  String get keyboardShortcuts;

  /// No description provided for @laserHint.
  ///
  /// In de, this message translates to:
  /// **'Zum Zeigen beim Präsentieren – die Spur verschwindet nach kurzer Zeit und wird nie gespeichert.'**
  String get laserHint;

  /// No description provided for @nextPage.
  ///
  /// In de, this message translates to:
  /// **'Nächste Seite'**
  String get nextPage;

  /// No description provided for @previousPage.
  ///
  /// In de, this message translates to:
  /// **'Vorherige Seite'**
  String get previousPage;

  /// No description provided for @noStickersYet.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Sticker hier.'**
  String get noStickersYet;

  /// No description provided for @notebookMenu.
  ///
  /// In de, this message translates to:
  /// **'Notizbuch'**
  String get notebookMenu;

  /// No description provided for @opacity.
  ///
  /// In de, this message translates to:
  /// **'Deckkraft'**
  String get opacity;

  /// No description provided for @pageManagement.
  ///
  /// In de, this message translates to:
  /// **'Seiten'**
  String get pageManagement;

  /// No description provided for @pageOverview.
  ///
  /// In de, this message translates to:
  /// **'Seitenübersicht'**
  String get pageOverview;

  /// No description provided for @palette.
  ///
  /// In de, this message translates to:
  /// **'Palette'**
  String get palette;

  /// No description provided for @penColors.
  ///
  /// In de, this message translates to:
  /// **'Meine Farben'**
  String get penColors;

  /// No description provided for @readOnly.
  ///
  /// In de, this message translates to:
  /// **'Nur lesen'**
  String get readOnly;

  /// No description provided for @removeColorHint.
  ///
  /// In de, this message translates to:
  /// **'Lange drücken zum Entfernen'**
  String get removeColorHint;

  /// No description provided for @rotatePage.
  ///
  /// In de, this message translates to:
  /// **'Seite drehen'**
  String get rotatePage;

  /// No description provided for @selectAll.
  ///
  /// In de, this message translates to:
  /// **'Alles auswählen'**
  String get selectAll;

  /// No description provided for @shapeArrow.
  ///
  /// In de, this message translates to:
  /// **'Pfeil'**
  String get shapeArrow;

  /// No description provided for @shapeAuto.
  ///
  /// In de, this message translates to:
  /// **'Freihand erkennen'**
  String get shapeAuto;

  /// No description provided for @shapeAutoHint.
  ///
  /// In de, this message translates to:
  /// **'Freihand zeichnen – die Form wird automatisch erkannt.'**
  String get shapeAutoHint;

  /// No description provided for @shapeDragHint.
  ///
  /// In de, this message translates to:
  /// **'Auf der Seite aufziehen. Linien rasten bei 45° ein, ⇧ hält Proportionen.'**
  String get shapeDragHint;

  /// No description provided for @shapeRoundedRect.
  ///
  /// In de, this message translates to:
  /// **'Abgerundet'**
  String get shapeRoundedRect;

  /// No description provided for @stickerCustom.
  ///
  /// In de, this message translates to:
  /// **'Eigene'**
  String get stickerCustom;

  /// No description provided for @stickerDeco.
  ///
  /// In de, this message translates to:
  /// **'Deko'**
  String get stickerDeco;

  /// No description provided for @stickerFaces.
  ///
  /// In de, this message translates to:
  /// **'Gesichter'**
  String get stickerFaces;

  /// No description provided for @stickerMarks.
  ///
  /// In de, this message translates to:
  /// **'Markierungen'**
  String get stickerMarks;

  /// No description provided for @stickerNotes.
  ///
  /// In de, this message translates to:
  /// **'Notizzettel'**
  String get stickerNotes;

  /// No description provided for @stickersRecent.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt'**
  String get stickersRecent;

  /// No description provided for @stickerHint.
  ///
  /// In de, this message translates to:
  /// **'Antippen fügt ein · lange drücken = Favorit'**
  String get stickerHint;

  /// No description provided for @straightLine.
  ///
  /// In de, this message translates to:
  /// **'Gerade Linien'**
  String get straightLine;

  /// No description provided for @style.
  ///
  /// In de, this message translates to:
  /// **'Stil'**
  String get style;

  /// No description provided for @textBackground.
  ///
  /// In de, this message translates to:
  /// **'Hintergrund'**
  String get textBackground;

  /// No description provided for @textToolHint.
  ///
  /// In de, this message translates to:
  /// **'Auf die Seite tippen, um ein Textfeld anzulegen.'**
  String get textToolHint;

  /// No description provided for @toolElements.
  ///
  /// In de, this message translates to:
  /// **'Sticker'**
  String get toolElements;

  /// No description provided for @toolHand.
  ///
  /// In de, this message translates to:
  /// **'Hand (nur verschieben)'**
  String get toolHand;

  /// No description provided for @toolLaser.
  ///
  /// In de, this message translates to:
  /// **'Laserpointer'**
  String get toolLaser;

  /// No description provided for @rotate.
  ///
  /// In de, this message translates to:
  /// **'Drehen'**
  String get rotate;

  /// No description provided for @crop.
  ///
  /// In de, this message translates to:
  /// **'Zuschneiden'**
  String get crop;

  /// No description provided for @resetCrop.
  ///
  /// In de, this message translates to:
  /// **'Zurücksetzen'**
  String get resetCrop;

  /// No description provided for @fillColor.
  ///
  /// In de, this message translates to:
  /// **'Füllung'**
  String get fillColor;

  /// No description provided for @templateSmallGrid.
  ///
  /// In de, this message translates to:
  /// **'Kleine Karos'**
  String get templateSmallGrid;

  /// No description provided for @templateLargeGrid.
  ///
  /// In de, this message translates to:
  /// **'Große Karos'**
  String get templateLargeGrid;

  /// No description provided for @templateWideRuled.
  ///
  /// In de, this message translates to:
  /// **'Weit liniert'**
  String get templateWideRuled;

  /// No description provided for @outlineThickness.
  ///
  /// In de, this message translates to:
  /// **'Konturstärke'**
  String get outlineThickness;

  /// No description provided for @penCategory.
  ///
  /// In de, this message translates to:
  /// **'Stifte'**
  String get penCategory;

  /// No description provided for @allColors.
  ///
  /// In de, this message translates to:
  /// **'Alle Farben'**
  String get allColors;

  /// No description provided for @scribbleErase.
  ///
  /// In de, this message translates to:
  /// **'Wegkritzeln löscht'**
  String get scribbleErase;

  /// No description provided for @customize.
  ///
  /// In de, this message translates to:
  /// **'Anpassen'**
  String get customize;

  /// No description provided for @preview.
  ///
  /// In de, this message translates to:
  /// **'Vorschau'**
  String get preview;

  /// No description provided for @headerColor.
  ///
  /// In de, this message translates to:
  /// **'Kopfleiste'**
  String get headerColor;

  /// No description provided for @notepadColor.
  ///
  /// In de, this message translates to:
  /// **'Notizblock-Papier'**
  String get notepadColor;

  /// No description provided for @accentColor.
  ///
  /// In de, this message translates to:
  /// **'Akzentfarbe'**
  String get accentColor;

  /// No description provided for @workspaceColor.
  ///
  /// In de, this message translates to:
  /// **'Arbeitsfläche'**
  String get workspaceColor;

  /// No description provided for @subBarColor.
  ///
  /// In de, this message translates to:
  /// **'Werkzeugleiste'**
  String get subBarColor;

  /// No description provided for @resetColors.
  ///
  /// In de, this message translates to:
  /// **'Farben zurücksetzen'**
  String get resetColors;

  /// No description provided for @scanDocument.
  ///
  /// In de, this message translates to:
  /// **'Dokument scannen'**
  String get scanDocument;

  /// No description provided for @scanStarting.
  ///
  /// In de, this message translates to:
  /// **'Kamera wird gestartet …'**
  String get scanStarting;

  /// No description provided for @scanHintPoint.
  ///
  /// In de, this message translates to:
  /// **'Richte die Kamera auf ein Arbeitsblatt'**
  String get scanHintPoint;

  /// No description provided for @scanHintHold.
  ///
  /// In de, this message translates to:
  /// **'Ruhig halten …'**
  String get scanHintHold;

  /// No description provided for @scanHintCloser.
  ///
  /// In de, this message translates to:
  /// **'Näher heran'**
  String get scanHintCloser;

  /// No description provided for @scanHintDark.
  ///
  /// In de, this message translates to:
  /// **'Mehr Licht nötig'**
  String get scanHintDark;

  /// No description provided for @scanHintReady.
  ///
  /// In de, this message translates to:
  /// **'Bereit – Auslöser tippen'**
  String get scanHintReady;

  /// No description provided for @scanHintCapturing.
  ///
  /// In de, this message translates to:
  /// **'Wird aufgenommen …'**
  String get scanHintCapturing;

  /// No description provided for @scanProcessing.
  ///
  /// In de, this message translates to:
  /// **'Wird verarbeitet …'**
  String get scanProcessing;

  /// No description provided for @scanAuto.
  ///
  /// In de, this message translates to:
  /// **'Auto'**
  String get scanAuto;

  /// No description provided for @scanManual.
  ///
  /// In de, this message translates to:
  /// **'Manuell'**
  String get scanManual;

  /// No description provided for @scanAutoCaptureOn.
  ///
  /// In de, this message translates to:
  /// **'Automatische Aufnahme: an'**
  String get scanAutoCaptureOn;

  /// No description provided for @scanAutoCaptureOff.
  ///
  /// In de, this message translates to:
  /// **'Automatische Aufnahme: aus'**
  String get scanAutoCaptureOff;

  /// No description provided for @scanFlash.
  ///
  /// In de, this message translates to:
  /// **'Licht'**
  String get scanFlash;

  /// No description provided for @scanSwitchCamera.
  ///
  /// In de, this message translates to:
  /// **'Kamera wechseln'**
  String get scanSwitchCamera;

  /// No description provided for @scanImport.
  ///
  /// In de, this message translates to:
  /// **'Foto importieren'**
  String get scanImport;

  /// No description provided for @scanShutter.
  ///
  /// In de, this message translates to:
  /// **'Aufnehmen'**
  String get scanShutter;

  /// No description provided for @scanClose.
  ///
  /// In de, this message translates to:
  /// **'Scanner schließen'**
  String get scanClose;

  /// No description provided for @scanReview.
  ///
  /// In de, this message translates to:
  /// **'Scans prüfen'**
  String get scanReview;

  /// No description provided for @scanMore.
  ///
  /// In de, this message translates to:
  /// **'Weitere scannen'**
  String get scanMore;

  /// No description provided for @scanRetake.
  ///
  /// In de, this message translates to:
  /// **'Neu aufnehmen'**
  String get scanRetake;

  /// No description provided for @scanCrop.
  ///
  /// In de, this message translates to:
  /// **'Zuschneiden'**
  String get scanCrop;

  /// No description provided for @scanCropHint.
  ///
  /// In de, this message translates to:
  /// **'Ziehe die Ecken auf die Ecken des Blatts'**
  String get scanCropHint;

  /// No description provided for @scanRotateLeft.
  ///
  /// In de, this message translates to:
  /// **'Links drehen'**
  String get scanRotateLeft;

  /// No description provided for @scanRotateRight.
  ///
  /// In de, this message translates to:
  /// **'Rechts drehen'**
  String get scanRotateRight;

  /// No description provided for @scanDelete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get scanDelete;

  /// No description provided for @scanFilterAuto.
  ///
  /// In de, this message translates to:
  /// **'Auto'**
  String get scanFilterAuto;

  /// No description provided for @scanFilterColor.
  ///
  /// In de, this message translates to:
  /// **'Farbe'**
  String get scanFilterColor;

  /// No description provided for @scanFilterGray.
  ///
  /// In de, this message translates to:
  /// **'Graustufen'**
  String get scanFilterGray;

  /// No description provided for @scanFilterBW.
  ///
  /// In de, this message translates to:
  /// **'Schwarzweiß'**
  String get scanFilterBW;

  /// No description provided for @scanFilterOriginal.
  ///
  /// In de, this message translates to:
  /// **'Original'**
  String get scanFilterOriginal;

  /// No description provided for @scanCornersAuto.
  ///
  /// In de, this message translates to:
  /// **'Automatisch'**
  String get scanCornersAuto;

  /// No description provided for @scanCornersFull.
  ///
  /// In de, this message translates to:
  /// **'Ganzes Bild'**
  String get scanCornersFull;

  /// No description provided for @scanNotDetected.
  ///
  /// In de, this message translates to:
  /// **'Kein Blatt erkannt – über „Zuschneiden“ anpassen'**
  String get scanNotDetected;

  /// No description provided for @scanErrDenied.
  ///
  /// In de, this message translates to:
  /// **'Kein Zugriff auf die Kamera. Erlaube den Kamerazugriff für diese Seite (Safari: „aA“ in der Adressleiste → Website-Einstellungen → Kamera) und versuche es erneut.'**
  String get scanErrDenied;

  /// No description provided for @scanErrNotFound.
  ///
  /// In de, this message translates to:
  /// **'Keine Kamera gefunden.'**
  String get scanErrNotFound;

  /// No description provided for @scanErrInUse.
  ///
  /// In de, this message translates to:
  /// **'Die Kamera wird gerade von einer anderen App oder einem anderen Tab benutzt.'**
  String get scanErrInUse;

  /// No description provided for @scanErrUnsupported.
  ///
  /// In de, this message translates to:
  /// **'Die Kamera lässt sich hier nicht öffnen. Die Seite muss über HTTPS geöffnet sein, und der Browser muss Kamerazugriff unterstützen.'**
  String get scanErrUnsupported;

  /// No description provided for @scanErrUnknown.
  ///
  /// In de, this message translates to:
  /// **'Die Kamera konnte nicht gestartet werden.'**
  String get scanErrUnknown;

  /// No description provided for @scanTryAgain.
  ///
  /// In de, this message translates to:
  /// **'Erneut versuchen'**
  String get scanTryAgain;

  /// No description provided for @scanCaptureFailed.
  ///
  /// In de, this message translates to:
  /// **'Die Aufnahme ist fehlgeschlagen.'**
  String get scanCaptureFailed;

  /// No description provided for @scanDiscardTitle.
  ///
  /// In de, this message translates to:
  /// **'Scans verwerfen?'**
  String get scanDiscardTitle;

  /// No description provided for @scanDiscard.
  ///
  /// In de, this message translates to:
  /// **'Verwerfen'**
  String get scanDiscard;

  /// No description provided for @scanInserting.
  ///
  /// In de, this message translates to:
  /// **'Scans werden eingefügt …'**
  String get scanInserting;

  /// No description provided for @scanInsertFailed.
  ///
  /// In de, this message translates to:
  /// **'Die Scans konnten nicht eingefügt werden.'**
  String get scanInsertFailed;

  /// No description provided for @scanPageOf.
  ///
  /// In de, this message translates to:
  /// **'Seite {index} von {count}'**
  String scanPageOf(int index, int count);

  /// No description provided for @scanSaveCount.
  ///
  /// In de, this message translates to:
  /// **'Sichern ({count})'**
  String scanSaveCount(int count);

  /// No description provided for @scanDiscardBody.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Die gescannte Seite geht verloren.} other{Die {count} gescannten Seiten gehen verloren.}}'**
  String scanDiscardBody(int count);

  /// No description provided for @scanHintNext.
  ///
  /// In de, this message translates to:
  /// **'Erfasst – nächste Seite hinlegen oder auslösen'**
  String get scanHintNext;

  /// No description provided for @scanFilterInk.
  ///
  /// In de, this message translates to:
  /// **'Nur Schrift'**
  String get scanFilterInk;

  /// No description provided for @scannerSettings.
  ///
  /// In de, this message translates to:
  /// **'Dokumentenscanner'**
  String get scannerSettings;

  /// No description provided for @scanUseSystem.
  ///
  /// In de, this message translates to:
  /// **'Apple-Scanner verwenden'**
  String get scanUseSystem;

  /// No description provided for @scanUseSystemHint.
  ///
  /// In de, this message translates to:
  /// **'Beste Bildqualität mit der vollen Kamera. Aus: eigener Scanner mit blauem Rahmen.'**
  String get scanUseSystemHint;

  /// No description provided for @eraserAllHint.
  ///
  /// In de, this message translates to:
  /// **'Radiert alles, was er berührt: Striche nur an der berührten Stelle, Textmarker, Formen, Texte, Bilder und Sticker.'**
  String get eraserAllHint;

  /// No description provided for @toolAccessories.
  ///
  /// In de, this message translates to:
  /// **'Zubehör'**
  String get toolAccessories;

  /// No description provided for @accCustomize.
  ///
  /// In de, this message translates to:
  /// **'Anpassen'**
  String get accCustomize;

  /// No description provided for @accCustomizeHint.
  ///
  /// In de, this message translates to:
  /// **'Zubehör als eigenen Knopf in die Werkzeugleiste legen oder wieder entfernen.'**
  String get accCustomizeHint;

  /// No description provided for @accAdd.
  ///
  /// In de, this message translates to:
  /// **'Hinzufügen'**
  String get accAdd;

  /// No description provided for @accRemove.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get accRemove;

  /// No description provided for @accRuler.
  ///
  /// In de, this message translates to:
  /// **'Lineal'**
  String get accRuler;

  /// No description provided for @accRulerHint.
  ///
  /// In de, this message translates to:
  /// **'Gerade Linien ziehen'**
  String get accRulerHint;

  /// No description provided for @accZoom.
  ///
  /// In de, this message translates to:
  /// **'Zoom-Ansicht'**
  String get accZoom;

  /// No description provided for @accZoomHint.
  ///
  /// In de, this message translates to:
  /// **'Groß schreiben, klein einfügen'**
  String get accZoomHint;

  /// No description provided for @accRecorder.
  ///
  /// In de, this message translates to:
  /// **'Aufnahme'**
  String get accRecorder;

  /// No description provided for @accRecorderHint.
  ///
  /// In de, this message translates to:
  /// **'Audio aufnehmen'**
  String get accRecorderHint;

  /// No description provided for @accTimer.
  ///
  /// In de, this message translates to:
  /// **'Zeitmesser'**
  String get accTimer;

  /// No description provided for @accTimerHint.
  ///
  /// In de, this message translates to:
  /// **'Timer und Stoppuhr'**
  String get accTimerHint;

  /// No description provided for @timerCountdown.
  ///
  /// In de, this message translates to:
  /// **'Timer'**
  String get timerCountdown;

  /// No description provided for @timerStopwatch.
  ///
  /// In de, this message translates to:
  /// **'Stoppuhr'**
  String get timerStopwatch;

  /// No description provided for @timerDone.
  ///
  /// In de, this message translates to:
  /// **'Zeit ist um!'**
  String get timerDone;

  /// No description provided for @timerStart.
  ///
  /// In de, this message translates to:
  /// **'Start'**
  String get timerStart;

  /// No description provided for @timerPause.
  ///
  /// In de, this message translates to:
  /// **'Pause'**
  String get timerPause;

  /// No description provided for @timerReset.
  ///
  /// In de, this message translates to:
  /// **'Zurücksetzen'**
  String get timerReset;

  /// No description provided for @recHint.
  ///
  /// In de, this message translates to:
  /// **'Tippe auf den Knopf zum Aufnehmen'**
  String get recHint;

  /// No description provided for @recRunning.
  ///
  /// In de, this message translates to:
  /// **'Aufnahme läuft …'**
  String get recRunning;

  /// No description provided for @recPaused.
  ///
  /// In de, this message translates to:
  /// **'Pausiert'**
  String get recPaused;

  /// No description provided for @recPause.
  ///
  /// In de, this message translates to:
  /// **'Pausieren'**
  String get recPause;

  /// No description provided for @recResume.
  ///
  /// In de, this message translates to:
  /// **'Fortsetzen'**
  String get recResume;

  /// No description provided for @recNoPermission.
  ///
  /// In de, this message translates to:
  /// **'Kein Zugriff aufs Mikrofon – bitte in den Einstellungen erlauben.'**
  String get recNoPermission;

  /// No description provided for @recEmpty.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Aufnahmen in diesem Notizbuch.'**
  String get recEmpty;

  /// No description provided for @recName.
  ///
  /// In de, this message translates to:
  /// **'Aufnahme {n}'**
  String recName(int n);

  /// No description provided for @zoomSmaller.
  ///
  /// In de, this message translates to:
  /// **'Größerer Ausschnitt'**
  String get zoomSmaller;

  /// No description provided for @zoomLarger.
  ///
  /// In de, this message translates to:
  /// **'Kleinerer Ausschnitt'**
  String get zoomLarger;

  /// No description provided for @zoomBack.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get zoomBack;

  /// No description provided for @zoomForward.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get zoomForward;

  /// No description provided for @zoomNewLine.
  ///
  /// In de, this message translates to:
  /// **'Zeile'**
  String get zoomNewLine;

  /// No description provided for @zoomAuto.
  ///
  /// In de, this message translates to:
  /// **'Auto'**
  String get zoomAuto;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
