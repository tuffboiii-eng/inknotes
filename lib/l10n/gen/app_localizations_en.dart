// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'InkNotes';

  @override
  String get documents => 'Documents';

  @override
  String get favorites => 'Favorites';

  @override
  String get trash => 'Trash';

  @override
  String get settings => 'Settings';

  @override
  String get folders => 'Folders';

  @override
  String get search => 'Search';

  @override
  String get searchHint => 'Search titles and notes';

  @override
  String get newItem => 'New';

  @override
  String get newNotebook => 'Notebook';

  @override
  String get newFolder => 'Folder';

  @override
  String get importPdf => 'Import PDF';

  @override
  String get importPdfSoon => 'PDF import arrives in phase 3.';

  @override
  String get createNotebookTitle => 'New Notebook';

  @override
  String get createFolderTitle => 'New Folder';

  @override
  String get untitledNotebook => 'Untitled Notebook';

  @override
  String get untitledFolder => 'New Folder';

  @override
  String get title => 'Title';

  @override
  String get name => 'Name';

  @override
  String get cover => 'Cover';

  @override
  String get paper => 'Paper';

  @override
  String get paperColor => 'Paper color';

  @override
  String get format => 'Format';

  @override
  String get create => 'Create';

  @override
  String get cancel => 'Cancel';

  @override
  String get done => 'Done';

  @override
  String get save => 'Save';

  @override
  String get ok => 'OK';

  @override
  String get open => 'Open';

  @override
  String get rename => 'Rename';

  @override
  String get move => 'Move';

  @override
  String get moveTo => 'Move to …';

  @override
  String get duplicate => 'Duplicate';

  @override
  String get copySuffix => '(Copy)';

  @override
  String get changeCover => 'Change Cover';

  @override
  String get changeColor => 'Change Color';

  @override
  String get addFavorite => 'Add to Favorites';

  @override
  String get removeFavorite => 'Remove from Favorites';

  @override
  String get moveToTrash => 'Move to Trash';

  @override
  String get restore => 'Restore';

  @override
  String get deletePermanently => 'Delete Permanently';

  @override
  String get emptyTrash => 'Empty Trash';

  @override
  String get emptyTrashConfirm =>
      'All items in the trash will be deleted permanently. This cannot be undone.';

  @override
  String deleteConfirm(String name) {
    return '“$name” will be deleted permanently. This cannot be undone.';
  }

  @override
  String get trashInfo => 'Items are deleted automatically after 30 days.';

  @override
  String get trashEmpty => 'Trash is empty';

  @override
  String get noFavorites => 'No Favorites';

  @override
  String get noFavoritesHint => 'Star notebooks or folders to see them here.';

  @override
  String get emptyFolder => 'No documents yet';

  @override
  String get emptyFolderHint => 'Tap “New” to create a notebook or a folder.';

  @override
  String get noResults => 'No Results';

  @override
  String get select => 'Select';

  @override
  String selectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Items Selected',
      one: '1 Item Selected',
      zero: 'Select Items',
    );
    return '$_temp0';
  }

  @override
  String itemCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
      zero: 'Empty',
    );
    return '$_temp0';
  }

  @override
  String pageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String get sortBy => 'Sort by';

  @override
  String get sortModified => 'Date Modified';

  @override
  String get sortCreated => 'Date Created';

  @override
  String get sortTitle => 'Name';

  @override
  String get topLevel => 'Documents (top level)';

  @override
  String movedTo(String name) {
    return 'Moved to “$name”';
  }

  @override
  String get movedToTrash => 'Moved to trash';

  @override
  String get undo => 'Undo';

  @override
  String get appearance => 'Appearance';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System language';

  @override
  String get about => 'About';

  @override
  String get aboutText =>
      'Free, local note-taking app. No ads, no subscriptions, no cloud – your notes stay on this device.';

  @override
  String get version => 'Version';

  @override
  String get templateBlank => 'Blank';

  @override
  String get templateLined => 'Lined';

  @override
  String get templateGrid => 'Grid';

  @override
  String get templateDotted => 'Dotted';

  @override
  String get templatePlanner => 'Planner';

  @override
  String get formatA4Portrait => 'A4 Portrait';

  @override
  String get formatA4Landscape => 'A4 Landscape';

  @override
  String get formatLetter => 'US Letter';

  @override
  String get formatA5 => 'A5';

  @override
  String get editorComingSoon => 'Pens, eraser and tools arrive in phase 2.';

  @override
  String get today => 'Today';

  @override
  String get yesterday => 'Yesterday';

  @override
  String get back => 'Back';

  @override
  String get plannerWeek => 'Week';

  @override
  String get plannerNotes => 'Notes';

  @override
  String get addPage => 'Add page';

  @override
  String get redo => 'Redo';

  @override
  String get toolPen => 'Pen';

  @override
  String get toolHighlighter => 'Highlighter';

  @override
  String get toolEraser => 'Eraser';

  @override
  String get toolLasso => 'Lasso';

  @override
  String get toolShapes => 'Shapes';

  @override
  String get toolText => 'Text';

  @override
  String get toolImage => 'Image';

  @override
  String get comingLater => 'Coming in a later phase';

  @override
  String get penFountain => 'Fountain pen';

  @override
  String get penBallpoint => 'Ballpoint';

  @override
  String get penPencil => 'Pencil';

  @override
  String get penBrush => 'Brush';

  @override
  String get eraserStroke => 'Whole strokes';

  @override
  String get eraserArea => 'Area';

  @override
  String get fingerDrawing => 'Draw with finger';

  @override
  String get fingerDrawingHint =>
      'Off: fingers scroll and zoom, only the pencil writes.';

  @override
  String pageOf(int current, int total) {
    return '$current of $total';
  }

  @override
  String get hideToolbar => 'Hide tools';

  @override
  String get showToolbar => 'Show tools';

  @override
  String get chooseColor => 'Choose color';

  @override
  String get addColor => 'Add color';

  @override
  String get removeColor => 'Remove color';

  @override
  String get thickness => 'Thickness';

  @override
  String get fitPage => 'Fit page';

  @override
  String get gesturesHint => '2-finger tap = undo · 3-finger tap = redo';

  @override
  String get importingPdf => 'Importing PDF …';

  @override
  String get pdfImportFailed => 'The PDF could not be opened.';

  @override
  String get pages => 'Pages';

  @override
  String get insertPageBefore => 'Insert page before';

  @override
  String get insertPageAfter => 'Insert page after';

  @override
  String get duplicatePage => 'Duplicate page';

  @override
  String get deletePage => 'Delete page';

  @override
  String get pageDeleted => 'Page deleted';

  @override
  String get lastPageCannotDelete => 'The last page can\'t be deleted.';

  @override
  String get changeTemplate => 'Change template';

  @override
  String get applyToAllPages => 'Apply to all pages';

  @override
  String get thisPage => 'This page';

  @override
  String get allPages => 'All pages';

  @override
  String get sharePdf => 'Share as PDF';

  @override
  String get sharePagePng => 'Share page as image';

  @override
  String get exporting => 'Exporting …';

  @override
  String get exportFailed => 'Export failed.';

  @override
  String get share => 'Share';

  @override
  String get library => 'Library';

  @override
  String get closeTab => 'Close tab';

  @override
  String get insertPdf => 'Insert PDF';

  @override
  String pageNumber(int n) {
    return 'Page $n';
  }

  @override
  String get showPages => 'Show pages';

  @override
  String get pdfPage => 'PDF page';

  @override
  String get apply => 'Apply';

  @override
  String get templateCornell => 'Cornell';

  @override
  String get templateLegalPad => 'Legal pad';

  @override
  String get templateTodo => 'To-dos';

  @override
  String get templateMonthly => 'Monthly planner';

  @override
  String get templateMusic => 'Music paper';

  @override
  String get templateCover => 'Cover page';

  @override
  String get plannerMonth => 'Month';

  @override
  String get plannerTodo => 'To-do';

  @override
  String get plannerSummary => 'Summary';

  @override
  String get groupBasic => 'Classic';

  @override
  String get groupPlanning => 'Planning';

  @override
  String get groupMusic => 'Music';

  @override
  String get paperTemplates => 'Paper templates';

  @override
  String get covers => 'Covers';

  @override
  String get colorWhite => 'White';

  @override
  String get colorCream => 'Cream';

  @override
  String get colorYellow => 'Yellow';

  @override
  String get colorGray => 'Gray';

  @override
  String get colorDark => 'Dark';

  @override
  String get size => 'Size';

  @override
  String get titleLabel => 'Title';

  @override
  String get coverToggle => 'Cover';

  @override
  String get coverToggleHint => 'The cover is added as the first page.';

  @override
  String get portrait => 'Portrait';

  @override
  String get landscape => 'Landscape';

  @override
  String get importItem => 'Import';

  @override
  String get imageItem => 'Image';

  @override
  String get newDocument => 'New';

  @override
  String get moreItems => 'More';

  @override
  String get quickNote => 'Quick note';

  @override
  String get close => 'Close';

  @override
  String get coverToggleOff => 'No cover page';

  @override
  String get lassoHint => 'Circle content to select it';

  @override
  String get paste => 'Paste';

  @override
  String get bold => 'Bold';

  @override
  String get copy => 'Copy';

  @override
  String get cut => 'Cut';

  @override
  String get delete => 'Delete';

  @override
  String get color => 'Color';

  @override
  String get editText => 'Edit';

  @override
  String get insertImage => 'Insert image';

  @override
  String get imageInsertFailed => 'The image could not be inserted.';

  @override
  String get shapeLine => 'Line';

  @override
  String get shapeTriangle => 'Triangle';

  @override
  String get shapeRectangle => 'Rectangle';

  @override
  String get shapePolygon => 'Polygon';

  @override
  String get shapeEllipse => 'Ellipse';

  @override
  String get textPlaceholder => 'Type text';

  @override
  String get inNotes => 'In notes';

  @override
  String get searchInNotebook => 'Search in notebook';

  @override
  String get searching => 'Searching …';

  @override
  String hitCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String hitOf(int current, int total) {
    return 'Result $current of $total';
  }

  @override
  String get handwritingSearchAppOnly =>
      'Handwriting is only recognized in the iPad app – in the browser, typed text and titles are searchable.';

  @override
  String recognitionProgress(int done, int total) {
    return 'Reading handwriting … $done of $total pages';
  }

  @override
  String get recognitionDone => 'All pages are searchable.';

  @override
  String get searchTitle => 'Search';

  @override
  String get searchInfo =>
      'Handwriting, text in PDFs and images, and typed text boxes are recognized on the device and can be found with search – no internet needed.';

  @override
  String get backup => 'Backup';

  @override
  String get backupInfo =>
      'Saves all notebooks, folders, PDFs and images in one ZIP file. On iPad, store it e.g. in the Files app or iCloud Drive.';

  @override
  String get createBackup => 'Back up';

  @override
  String get restoreBackup => 'Restore';

  @override
  String get restoreConfirm =>
      'Notebooks from the backup will be added. Existing notebooks stay unchanged.';

  @override
  String restoreDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notebooks restored',
      one: '1 notebook restored',
    );
    return '$_temp0';
  }

  @override
  String get restoreNothingNew => 'Everything in the backup already exists.';

  @override
  String get restoreFailed => 'Restore failed';

  @override
  String get notABackup => 'This file is not an InkNotes backup.';

  @override
  String get backupFailed => 'Backup failed';

  @override
  String get noBackupYet => 'No backup created yet';

  @override
  String lastBackup(String date) {
    return 'Last backup: $date';
  }

  @override
  String get addCustomSticker => 'Image as sticker';

  @override
  String get alignment => 'Alignment';

  @override
  String get bookmarkPage => 'Bookmark page';

  @override
  String get removeBookmark => 'Remove bookmark';

  @override
  String get clearPage => 'Clear page';

  @override
  String get pageCleared => 'Page cleared';

  @override
  String get configureToolbar => 'Customize toolbar';

  @override
  String get customColor => 'Custom color';

  @override
  String get erasePen => 'Pen & shapes';

  @override
  String get eraserObject => 'Object';

  @override
  String get eraserObjectHint =>
      'Swipe over images, text boxes, shapes and stickers to remove them.';

  @override
  String get erases => 'Erases';

  @override
  String get favoriteColors => 'Favorites';

  @override
  String get recentColors => 'Recent';

  @override
  String get removeFavoriteColor => 'Remove from favorites';

  @override
  String get saveFavoriteColor => 'Save as favorite';

  @override
  String get fill => 'Fill';

  @override
  String get noFill => 'None';

  @override
  String get outline => 'Outline';

  @override
  String get fontSans => 'Sans';

  @override
  String get fontSerif => 'Serif';

  @override
  String get fontMono => 'Mono';

  @override
  String get fontRounded => 'Rounded';

  @override
  String get holdToShape => 'Hold to snap shape';

  @override
  String get italic => 'Italic';

  @override
  String get underline => 'Underline';

  @override
  String get keyboardShortcuts => 'Keyboard shortcuts';

  @override
  String get laserHint =>
      'For presenting – the trail fades after a moment and is never saved.';

  @override
  String get nextPage => 'Next page';

  @override
  String get previousPage => 'Previous page';

  @override
  String get noStickersYet => 'No stickers here yet.';

  @override
  String get notebookMenu => 'Notebook';

  @override
  String get opacity => 'Opacity';

  @override
  String get pageManagement => 'Pages';

  @override
  String get pageOverview => 'Page overview';

  @override
  String get palette => 'Palette';

  @override
  String get penColors => 'My colors';

  @override
  String get readOnly => 'Read only';

  @override
  String get removeColorHint => 'Long-press to remove';

  @override
  String get rotatePage => 'Rotate page';

  @override
  String get selectAll => 'Select all';

  @override
  String get shapeArrow => 'Arrow';

  @override
  String get shapeAuto => 'Auto-detect';

  @override
  String get shapeAutoHint =>
      'Draw freehand – the shape is recognized automatically.';

  @override
  String get shapeDragHint =>
      'Drag on the page. Lines snap at 45°, ⇧ keeps proportions.';

  @override
  String get shapeRoundedRect => 'Rounded';

  @override
  String get stickerCustom => 'Custom';

  @override
  String get stickerDeco => 'Decor';

  @override
  String get stickerFaces => 'Faces';

  @override
  String get stickerMarks => 'Marks';

  @override
  String get stickerNotes => 'Notes';

  @override
  String get stickersRecent => 'Recent';

  @override
  String get stickerHint => 'Tap to insert · long-press to favorite';

  @override
  String get straightLine => 'Straight lines';

  @override
  String get style => 'Style';

  @override
  String get textBackground => 'Background';

  @override
  String get textToolHint => 'Tap the page to add a text box.';

  @override
  String get toolElements => 'Stickers';

  @override
  String get toolHand => 'Hand (pan only)';

  @override
  String get toolLaser => 'Laser pointer';

  @override
  String get rotate => 'Rotate';

  @override
  String get crop => 'Crop';

  @override
  String get resetCrop => 'Reset';

  @override
  String get fillColor => 'Fill';

  @override
  String get templateSmallGrid => 'Small grid';

  @override
  String get templateLargeGrid => 'Large grid';

  @override
  String get templateWideRuled => 'Wide ruled';

  @override
  String get outlineThickness => 'Outline thickness';

  @override
  String get penCategory => 'Pens';

  @override
  String get allColors => 'All colors';

  @override
  String get scribbleErase => 'Scribble to erase';

  @override
  String get customize => 'Customize';

  @override
  String get preview => 'Preview';

  @override
  String get headerColor => 'Header bar';

  @override
  String get notepadColor => 'Notepad paper';

  @override
  String get accentColor => 'Accent color';

  @override
  String get workspaceColor => 'Workspace';

  @override
  String get subBarColor => 'Tool bar';

  @override
  String get resetColors => 'Reset colors';

  @override
  String get scanDocument => 'Scan document';

  @override
  String get scanStarting => 'Starting camera …';

  @override
  String get scanHintPoint => 'Point your camera at a worksheet';

  @override
  String get scanHintHold => 'Hold steady …';

  @override
  String get scanHintCloser => 'Move closer';

  @override
  String get scanHintDark => 'More light needed';

  @override
  String get scanHintReady => 'Ready – tap the shutter';

  @override
  String get scanHintCapturing => 'Capturing …';

  @override
  String get scanProcessing => 'Processing …';

  @override
  String get scanAuto => 'Auto';

  @override
  String get scanManual => 'Manual';

  @override
  String get scanAutoCaptureOn => 'Auto capture: on';

  @override
  String get scanAutoCaptureOff => 'Auto capture: off';

  @override
  String get scanFlash => 'Flash';

  @override
  String get scanSwitchCamera => 'Switch camera';

  @override
  String get scanImport => 'Import photo';

  @override
  String get scanShutter => 'Capture';

  @override
  String get scanClose => 'Close scanner';

  @override
  String get scanReview => 'Review scans';

  @override
  String get scanMore => 'Scan more';

  @override
  String get scanRetake => 'Retake';

  @override
  String get scanCrop => 'Crop';

  @override
  String get scanCropHint => 'Drag the corners onto the corners of the page';

  @override
  String get scanRotateLeft => 'Rotate left';

  @override
  String get scanRotateRight => 'Rotate right';

  @override
  String get scanDelete => 'Delete';

  @override
  String get scanFilterAuto => 'Auto';

  @override
  String get scanFilterColor => 'Color';

  @override
  String get scanFilterGray => 'Grayscale';

  @override
  String get scanFilterBW => 'Black & white';

  @override
  String get scanFilterOriginal => 'Original';

  @override
  String get scanCornersAuto => 'Auto detect';

  @override
  String get scanCornersFull => 'Full image';

  @override
  String get scanNotDetected => 'No page detected – adjust with “Crop”';

  @override
  String get scanErrDenied =>
      'Camera access was denied. Allow camera access for this site (Safari: “aA” in the address bar → Website Settings → Camera) and try again.';

  @override
  String get scanErrNotFound => 'No camera found.';

  @override
  String get scanErrInUse => 'The camera is being used by another app or tab.';

  @override
  String get scanErrUnsupported =>
      'The camera can’t be opened here. The page must be served over HTTPS and the browser must support camera access.';

  @override
  String get scanErrUnknown => 'The camera could not be started.';

  @override
  String get scanTryAgain => 'Try again';

  @override
  String get scanCaptureFailed => 'Capture failed.';

  @override
  String get scanDiscardTitle => 'Discard scans?';

  @override
  String get scanDiscard => 'Discard';

  @override
  String get scanInserting => 'Inserting scans …';

  @override
  String get scanInsertFailed => 'The scans could not be inserted.';

  @override
  String scanPageOf(int index, int count) {
    return 'Page $index of $count';
  }

  @override
  String scanSaveCount(int count) {
    return 'Save ($count)';
  }

  @override
  String scanDiscardBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count scanned pages will be lost.',
      one: 'The scanned page will be lost.',
    );
    return '$_temp0';
  }

  @override
  String get scanHintNext =>
      'Captured – place the next page or tap the shutter';

  @override
  String get scanFilterInk => 'Ink only';

  @override
  String get scannerSettings => 'Document scanner';

  @override
  String get scanUseSystem => 'Use Apple scanner';

  @override
  String get scanUseSystemHint =>
      'Best image quality using the full camera. Off: built-in scanner with the blue frame.';

  @override
  String get eraserAllHint =>
      'Erases everything it touches: strokes only where touched, highlighter, shapes, text, images and stickers.';

  @override
  String get toolAccessories => 'Accessories';

  @override
  String get accCustomize => 'Customize';

  @override
  String get accCustomizeHint =>
      'Add an accessory to the toolbar as its own button, or remove it.';

  @override
  String get accAdd => 'Add';

  @override
  String get accRemove => 'Remove';

  @override
  String get accRuler => 'Ruler';

  @override
  String get accRulerHint => 'Draw straight lines';

  @override
  String get accZoom => 'Zoom window';

  @override
  String get accZoomHint => 'Write big, place small';

  @override
  String get accRecorder => 'Recording';

  @override
  String get accRecorderHint => 'Record audio';

  @override
  String get accTimer => 'Timer';

  @override
  String get accTimerHint => 'Timer and stopwatch';

  @override
  String get timerCountdown => 'Timer';

  @override
  String get timerStopwatch => 'Stopwatch';

  @override
  String get timerDone => 'Time\'s up!';

  @override
  String get timerStart => 'Start';

  @override
  String get timerPause => 'Pause';

  @override
  String get timerReset => 'Reset';

  @override
  String get recHint => 'Tap the button to record';

  @override
  String get recRunning => 'Recording …';

  @override
  String get recPaused => 'Paused';

  @override
  String get recPause => 'Pause';

  @override
  String get recResume => 'Resume';

  @override
  String get recNoPermission =>
      'No microphone access – please allow it in Settings.';

  @override
  String get recEmpty => 'No recordings in this notebook yet.';

  @override
  String recName(int n) {
    return 'Recording $n';
  }

  @override
  String get zoomSmaller => 'Larger area';

  @override
  String get zoomLarger => 'Smaller area';

  @override
  String get zoomBack => 'Back';

  @override
  String get zoomForward => 'Next';

  @override
  String get zoomNewLine => 'Line';

  @override
  String get zoomAuto => 'Auto';
}
