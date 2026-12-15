# InkNotes

Kostenlose, lokale Notiz-App für iPad und iPhone, geschrieben in Flutter.
Handschrift mit dem Apple Pencil, Notizbücher, Ordner, PDF-Beschriftung.
Keine Werbung, keine Abos, keine Cloud: alle Daten bleiben auf dem Gerät.

> **Ohne Mac entwickeln:** Die App wird auf GitHub Actions (macOS-Runner) zu einer
> unsignierten `.ipa` gebaut und unter Windows mit Sideloadly installiert.
> Die Schritt-für-Schritt-Anleitung steht in
> [docs/ANLEITUNG-WINDOWS.md](docs/ANLEITUNG-WINDOWS.md).

## Stand: Phase 1

| Phase | Inhalt | Status |
|---|---|---|
| 1 | Projekt, GitHub-Build, .ipa-Installation, Bibliothek | ✅ fertig |
| 2 | Editor: Stifte, Radierer, Undo/Redo, Zoom | offen |
| 3 | Seiten, Vorlagen, PDF-Import/-Export | offen |
| 4 | Lasso, Formen, Text, Bilder | offen |
| 5 | Handschrift-Suche, Backup, Politur | offen |

**Phase 1 enthält:**

- Bibliothek mit Cover-Karten (prozedural gezeichnete Cover in 6 Mustern und 10 Farben)
- Ordner und beliebig tiefe Unterordner, Seitenleiste mit Ordnerliste
- Favoriten, Suche (Titel), Sortierung (Änderungs-/Erstellungsdatum, Name, auf-/absteigend)
- Drag & Drop: Karte lange drücken und auf einen Ordner oder einen Eintrag der Seitenleiste
  ziehen (Dokumente, Favoriten, Papierkorb, Ordner)
- Mehrfachauswahl mit Werkzeugleiste (Favorit, Bewegen, Duplizieren, Löschen)
- Papierkorb mit Wiederherstellen, endgültigem Löschen und automatischer Leerung nach 30 Tagen
- „Neues Notizbuch“: Titel, Cover, Format (A4 hoch/quer, Letter, A5), Papiervorlage
  (leer, liniert, kariert, gepunktet, Planer), Papierfarbe
- Notizbuch öffnen: Seiten werden mit ihrer Vorlage angezeigt (der Editor folgt in Phase 2)
- Dark Mode (System/Hell/Dunkel), Deutsch und Englisch, Haptik, iPad-Split-View
  (die Oberfläche passt sich der Breite an: Seitenleiste oder Tab-Leiste)

## Architektur

```
lib/
  main.dart                  Start: Datenbank + Einstellungen laden, ProviderScope
  app.dart                   MaterialApp mit Cupertino-Look, Themes, Lokalisierung
  core/
    theme.dart               Farben, Hell/Dunkel-Themes, SF-Typografie
    settings.dart            Einstellungen (Theme, Sprache, Sortierung) via shared_preferences
    haptics.dart             Haptisches Feedback
  data/
    database.dart            Drift-Tabellen: Folders, Notebooks, Pages (+ generierte .g.dart)
    library_repository.dart  Alle Lese-/Schreibzugriffe, LibrarySnapshot für die UI
    providers.dart           Riverpod-Provider (Datenbank, Repository, Bibliotheks-Stream)
  models/
    enums.dart               Papiervorlagen, Formate, Cover-Muster, Sortierung, Farben
  features/
    library/                 Bibliothek: Shell (Seitenleiste/Tabs), Ordner-, Favoriten-,
      widgets/               Papierkorb-Ansicht, Karten, Raster, Menüs, Dialoge
    paper/paper_painter.dart Zeichnet Papiervorlagen (Vorschau, Editor, später PDF-Export)
    editor/editor_screen.dart Notizbuch-Ansicht (ab Phase 2 der Zeichen-Editor)
    settings/                Einstellungsblatt
  l10n/                      app_de.arb / app_en.arb (+ generierter Code in gen/)
ios/                         Xcode-Projekt (von Flutter erzeugt, iOS 16+)
web/                         Browser-Version zum Testen (inkl. sqlite3.wasm + drift_worker.js)
test/                        Repository- und Widget-Tests
tool/make_icon.py            Erzeugt das App-Icon
.github/workflows/build-ios.yml  Cloud-Build der .ipa
```

**Schichten:** UI (Widgets) → Riverpod-Provider → `LibraryRepository` → Drift (SQLite).
Die UI liest einen reaktiven `LibrarySnapshot`-Stream; jede Änderung in der Datenbank
aktualisiert automatisch alle Ansichten.

**Datenmodell:** Ordner (mit `parentId`), Notizbücher (mit `folderId`) und Seiten. Seiten
haben schon Felder für Striche (Phase 2), PDF-Seitenindex (Phase 3), Elemente wie Text und
Bilder (Phase 4) und erkannten Handschrift-Text (Phase 5). „Löschen“ setzt nur `deletedAt`
(Papierkorb); endgültig gelöscht wird erst aus dem Papierkorb.

### Pakete

| Paket | Zweck | iOS ohne Mac-Konfiguration |
|---|---|---|
| `drift`, `drift_flutter` | SQLite-Datenbank (SQLite wird per Build-Hook mitgeliefert) | ✅ |
| `flutter_riverpod` | State-Management | ✅ (reines Dart) |
| `shared_preferences`, `path_provider` | Einstellungen, Dateipfade | ✅ |
| `intl`, `flutter_localizations` | Datumsformate, Deutsch/Englisch | ✅ |
| `uuid` | IDs | ✅ (reines Dart) |
| `material_ui`, `cupertino_ui` | Widget-Bibliotheken (seit Flutter 3.47 eigene Pakete) | ✅ |

Spätere Phasen (werden dann geprüft): `perfect_freehand` (Strichglättung), `pdf`,
`pdfx`/`printing` (PDF), `file_picker`, `share_plus`, `image_picker`,
`google_mlkit_digital_ink_recognition` (Handschrift, nur auf echtem Gerät).

## Lokal entwickeln (Windows)

```powershell
flutter pub get
flutter run -d chrome          # App im Browser starten
flutter test                   # Tests
flutter analyze                # Code-Prüfung
```

Nach Änderungen an `lib/data/database.dart`:

```powershell
dart run build_runner build
```

Die Übersetzungen (`lib/l10n/*.arb`) werden bei `flutter run`/`flutter pub get`
automatisch neu erzeugt.

### Was nur auf dem iPad geprüft werden kann

- Apple Pencil, Druckstärke, Neigung, Handballenerkennung (ab Phase 2)
- Echte Schreib-Latenz und 120-Hz-Darstellung (ProMotion)
- Haptik (im Browser wirkungslos)
- SF-Pro-Schrift (der Browser zeigt eine Ersatzschrift)
- Dateien-App-Integration, Teilen, Split View / Slide Over
- Handschrifterkennung mit ML Kit (Phase 5)

## Lizenz der Gestaltung

Alle Grafiken (Cover, Ordner, Papiervorlagen, App-Icon) sind eigene, im Code erzeugte
Gestaltungen.
