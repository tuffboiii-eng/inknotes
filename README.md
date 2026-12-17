# InkNotes

Kostenlose, lokale Notiz-App für iPad und iPhone, geschrieben in Flutter.
Handschrift mit dem Apple Pencil, Notizbücher, Ordner, PDF-Beschriftung.
Keine Werbung, keine Abos, keine Cloud: alle Daten bleiben auf dem Gerät.

> **Ohne Mac entwickeln:** Die App wird auf GitHub Actions (macOS-Runner) zu einer
> unsignierten `.ipa` gebaut und unter Windows mit Sideloadly installiert.
> Die Schritt-für-Schritt-Anleitung steht in
> [docs/ANLEITUNG-WINDOWS.md](docs/ANLEITUNG-WINDOWS.md).

## Stand: Version 1.1 (alle Phasen fertig + neuer Editor)

| Phase | Inhalt | Status |
|---|---|---|
| 1 | Projekt, GitHub-Build, .ipa-Installation, Bibliothek | ✅ fertig |
| 2 | Editor: Stifte, Radierer, Undo/Redo, Zoom | ✅ fertig |
| 3 | Seiten, Vorlagen, PDF-Import/-Export | ✅ fertig |
| 4 | Lasso, Formen, Text, Bilder | ✅ fertig |
| 5 | Handschrift-Suche, Backup, Politur | ✅ fertig |

**Neugestaltung des Editors (Version 1.1):**

- Dunkle Arbeitsfläche, nachtblaue Navigationsleiste, anthrazitfarbene Werkzeugleiste,
  gedecktes Türkis für das aktive Werkzeug, warmweißes Papier; einheitliche Lucide-Symbole
- **Immer genau eine Seite**, zentriert und unverzerrt eingepasst – kein senkrechtes
  Scrollen zwischen Seiten. Blättern über ‹ › unten („3 / 12“), Seitenleiste,
  Wischen mit einem Finger (ungezoomt) oder ← →; Zoomen/Verschieben nur innerhalb der Seite
- Seite hinzufügen nur noch über das Seiten-Menü oben (kein „+“ mehr unter dem Papier)
- **Kopfleiste mit Werkzeugen in der Mitte** (ab iPad-Breite; schmaler in einer eigenen
  Zeile): Lasso, **Stifte**, Radierer, Text, Sticker, Bild, Formen, Laserpointer, Hand.
  Füller, Kugelschreiber, Bleistift, Pinsel und Marker (Textmarker) sind eine Gruppe
- **Schwebende Unterleiste** unter der Kopfleiste je Werkzeug: Arten | Stärken als
  Striche | Farben | „+“ (z. B. beim Radierer Modi und Größen, bei Text B/I/U, Größen,
  Farben). Erneutes Antippen des gewählten Eintrags öffnet die ausführlichen
  Einstellungen, den Größenregler bzw. die Farbauswahl; Tippen daneben schließt sie
  (ohne zu zeichnen), es ist immer höchstens ein Fenster offen
- Erneutes Antippen des aktiven Werkzeugs oben blendet die Unterleiste aus bzw. ein;
  das ausgewählte Werkzeug ist hell hinterlegt mit türkisem Symbol
- Farbauswahl: wenige Hauptfarben in einer Reihe, alle weiteren im Farbraster (Symbol
  daneben), dazu Favoriten, zuletzt benutzt und eine **Regenbogen-Auswahl** (Farbfeld plus
  Graustufen, ohne Zahlenwerte)
- **Wegkritzeln**: mit dem Stift hin und her über Geschriebenes kritzeln löscht es
  (widerrufbar, abschaltbar im Stift-Menü); auf leerer Fläche bleibt das Kritzeln stehen
- **Handballen-Erkennung**: während und kurz nach dem Schreiben mit dem Pencil werden
  Berührungen ignoriert (kein ungewolltes Blättern oder Verschieben, Striche brechen nicht ab)
- Eigene Stiftsymbole (Füller, Kugelschreiber, Bleistift, Pinsel, Marker) mit Spitze in
  der Tintenfarbe; beim Antippen erscheint kurz der Name des Werkzeugs
- Kopfleiste in dunklem Aubergine; Animationen beim Wählen von Werkzeugen und beim
  Einblenden der Unterleiste
- **Hand beim Schreiben**: leichtes Zittern der aufliegenden Hand verschiebt/zoomt nicht;
  hat die Hand doch gezoomt, setzt der aufsetzende Stift die Ansicht zurück.
  Doppeltippen zoomt nur mit dem Finger, nicht mit dem Stift.
- **Apple Pencil im Browser**: Stift-Ereignisse werden direkt aus Safari gelesen,
  damit Striche nicht mehr abbrechen oder mit dem nächsten Buchstaben verschmelzen.
- Einstellungen → Anpassen: Farben von Kopfleiste, Notizblock-Papier (für neue
  Notizen und Schnellnotizen), Akzent, Arbeitsfläche und Werkzeugleiste wählen –
  Vorgaben oder eigene Farbe per Regenbogen, mit Live-Vorschau und Zurücksetzen.
- **Glattere Tinte**: die Eingabepunkte werden mit einer Kurve durch alle gemessenen
  Punkte verdichtet – auch schnelle Striche bleiben rund statt eckig; der Pencil-Druck
  wird geglättet, damit der Rand ruhig bleibt
- Stift: Füller, Kugelschreiber, Bleistift, Pinsel; Stärken + Feinregler; eigene Farben,
  Palette, Farbfläche mit HEX-Eingabe, zuletzt benutzte Farben, Farb-Favoriten;
  **Halten am Strichende** macht eine saubere Form daraus
- **Größenregler** bei Stift, Textmarker, Radierer, Laserpointer und Formen: stufenloser
  Regler (Maus, Finger, Pencil) mit Zahlenwert, Live-Vorschau und drei Vorgaben; der Regler
  verstellt die gewählte Vorgabe, jedes Werkzeug merkt sich seine Größen
- Textmarker: Deckkraft, gerade Linien, liegt unter der Schrift
- Radierer: Bereich, ganze Striche oder Objekte (Bilder, Text, Formen, Sticker);
  wahlweise nur Stift oder nur Textmarker; „Seite leeren“ (widerrufbar)
- Formen: Linie, Pfeil, Rechteck, abgerundet, Ellipse, Dreieck, Fünfeck aufziehen
  (Linien rasten bei 45° ein, ⇧ hält Proportionen) oder freihand erkennen; Kontur und Füllung
- Lasso: verschieben, skalieren, **drehen** (Griff oben, rastet bei 15° ein),
  ausschneiden, kopieren, duplizieren, Farbe, Füllung, Bild zuschneiden, löschen, alles auswählen
- Text: Schriftart, Größe, Fett, Kursiv, Unterstrichen, Ausrichtung, Farbe, Hintergrund
- Sticker: rund 40 eigene Vektor-Sticker in Kategorien, zuletzt benutzt, Favoriten,
  eigene Bilder als Sticker; frei verschieb-, skalier- und drehbar
- Laserpointer: leuchtende Spur zum Präsentieren, verblasst von selbst, wird nie gespeichert
- Seiten: davor/danach einfügen, duplizieren, drehen (hoch/quer), Vorlage ändern,
  Lesezeichen, leeren, löschen; neue Vorlagen „kleine/große Karos“ und „weit liniert“
- „Mehr“: Hand-Werkzeug, Nur-lesen-Modus, Zeichnen mit dem Finger,
  Werkzeugleiste anpassen, Leisten ausblenden, Tastaturkürzel
- Tastatur: P/H/E/L/S/T/K/G wählen Werkzeuge, ← → blättern, ⌘A, ⌘0, ⌘Z/⇧⌘Z, ⌘C/⌘X/⌘V/⌘D, Esc
- Im Browser: kein Kontextmenü, keine Textauswahl, kein Gummiband-Scrollen, kein Seiten-Zoom

**Grenzen (technisch bedingt):** „Durchkritzeln zum Löschen“ und Gruppieren/Gruppierung
aufheben gibt es noch nicht – stattdessen Objekt-Radierer und Mehrfachauswahl mit dem Lasso.
Im Browser liefert Safari keine Pencil-Neigung; Handballenerkennung beruht darauf,
dass nur der Stift schreibt (Finger verschieben/zoomen).

**Dokumentenscanner (Arbeitsblätter abfotografieren):**

- In der iPad-App wird standardmäßig Apples eingebauter Dokumentenscanner (VisionKit)
  verwendet – volle Kameraauflösung und Apples Bildaufbereitung; danach geht es in die
  eigene Vorschau mit allen Filtern. Abschaltbar in Einstellungen → Dokumentenscanner
- Starten über den Scan-Knopf in der Kopfleiste, das Bild-Werkzeug („Dokument scannen“),
  das Seitenmenü oder das Menü der Seitenleiste
- Live-Erkennung der vier Blattecken mit blauem Rahmen; hält man still und ist das Bild
  scharf und hell genug, löst die Kamera automatisch aus (abschaltbar: „Auto/Manuell“)
- Entzerrung mit geschätztem echten Seitenverhältnis (auch schräg fotografiert → A4),
  Filter „Nur Schrift“ (Standard: nur die Striche in ihrer Farbe auf einem sauberen,
  leeren Blatt in der eingestellten Papierfarbe), Auto / Farbe / Graustufen /
  Schwarzweiß / Original, jeweils mit Schatten-Ausgleich
- Vorschau: drehen, Ecken anpassen, neu aufnehmen, löschen, Reihenfolge per Ziehen,
  Original durch langes Drücken vergleichen; mehrere Seiten auf einmal
- Jede Seite wird als eigene Seite hinter der aktuellen eingefügt (wie ein PDF-Hintergrund)
  und lässt sich mit allen Werkzeugen beschreiben
- Alles auf dem Gerät, reines Dart (keine Cloud, keine Schlüssel); im Browser über die
  Kamera-Freigabe (nur HTTPS), auf dem iPad über das `camera`-Plugin

**Phase 5 enthält (Suche & Datensicherung):**

- Handschrift-Suche: Die iPad-App liest im Hintergrund Handschrift, Text in PDFs und
  Text in Bildern mit Apples Vision-Framework – komplett auf dem Gerät, ohne Download,
  ohne Internet. Seiten werden erst gelesen, wenn sie ein paar Sekunden nicht bearbeitet
  wurden; nach jeder Änderung wird die Seite neu gelesen
- Suche in der Bibliothek: findet Titel **und** Inhalte („In Notizen“ mit Seite und
  Textausschnitt); antippen öffnet das Notizbuch direkt beim Treffer
- Suche im Notizbuch (Lupe in der Werkzeugleiste oder ⌘F): Treffer nach Seiten, mit
  Vor/Zurück, gelb hervorgehoben auf der Seite
- Datensicherung (Einstellungen): alle Notizbücher, Ordner, PDFs und Bilder als eine
  ZIP-Datei sichern (z. B. in iCloud Drive) und wiederherstellen – vorhandene Notizbücher
  bleiben unverändert, mehrfaches Einspielen erzeugt keine Duplikate
- Im Browser werden getippte Texte und Titel gefunden; Handschrift nur in der iPad-App

**Phase 4 enthält (Lasso, Formen, Text, Bilder):**

- Lasso: Inhalte umkreisen → auswählen (Striche, Textfelder, Bilder); verschieben,
  über den Griff unten rechts skalieren; Menü mit Ausschneiden, Kopieren, Duplizieren,
  Farbe, Löschen; „Einfügen“ in der Optionsleiste
- Formen-Werkzeug: grob zeichnen, wird automatisch zu Linie (rastet bei 45° ein),
  Dreieck, Rechteck, Vieleck oder Ellipse
- Textfelder: Werkzeug „Aa“, auf die Seite tippen und schreiben; drei Größen, Fett, Farben;
  vorhandenes Textfeld antippen zum Bearbeiten
- Bilder einfügen (Fotos/Dateien), werden auf max. 2200 px verkleinert und im Notizbuch
  gespeichert; danach direkt mit dem Lasso verschieb- und skalierbar
- Alles mit Undo/Redo, in den Vorschaubildern sowie im PDF-/PNG-Export
- Tastatur (Magic Keyboard): ⌫ löschen, ⌘C/⌘X/⌘V/⌘D, Esc hebt die Auswahl auf

**Phase 3 enthält (Seiten & PDF):**

- Tabs: geöffnete Notizbücher als Tabs über dem Editor (wechseln, schließen,
  „Bibliothek“-Knopf links); Werkzeugleiste mit gleitender Auswahl-Markierung
- Seitenleiste mit Vorschaubildern: antippen springt (animiert) zur Seite,
  lange drücken und ziehen sortiert um, „⋯“ öffnet das Seitenmenü
- Seiten davor/danach einfügen, duplizieren (inkl. Tinte), löschen (mit Widerrufen),
  Vorlage und Papierfarbe ändern – für eine oder alle Seiten
- PDF importieren (Bibliothek → Neu → „PDF importieren“ oder im Editor ⋯ → „PDF einfügen“);
  PDF-Seiten behalten ihr Format und werden je nach Zoom scharf nachgerastert
- Exportieren & Teilen: ganzes Notizbuch als PDF, aktuelle Seite als PNG
  (iPad: Teilen-Blatt mit „In Dateien sichern“, Browser: Download)
- Weiche Animationen: Tabs, Seitenleiste, Ein-/Ausklappen der Leisten, Seitensprünge

**Phase 2 enthält (Editor):**

- Stifte: Füller, Kugelschreiber, Bleistift, Pinsel – mit Apple-Pencil-Druckstärke und
  geglätteten, an den Enden auslaufenden Strichen (`perfect_freehand`)
- Textmarker (liegt unter der Schrift, deckt sie nicht ab)
- Je Werkzeug 3 Stärken (nochmal tippen → Feinregler) und bis zu 8 Lieblingsfarben
  (nochmal tippen → Palette, „+“ fügt hinzu)
- Radierer: ganze Striche oder nur der berührte Bereich, 3 Größen
- Unbegrenztes Widerrufen/Wiederholen (Knöpfe, 2-/3-Finger-Tippen, Strg/⌘+Z)
- Zoomen (2 Finger, Strg+Mausrad) und Verschieben mit Schwung, Doppeltippen = einpassen
- Handballenerkennung: Finger scrollen/zoomen, nur der Stift schreibt
  („Mit Finger zeichnen“ im ⋯-Menü schaltet um)
- Einklappbare Werkzeugleiste, Seitenanzeige „1 von 3“, Seite hinzufügen
- Performance: nur sichtbare Seiten werden gebaut, jede Seite hat eigene Ebenen
  (Papier / fertige Tinte als zwischengespeichertes Bild / Live-Strich), Zoom und
  Verschieben zeichnen nichts neu; Speichern automatisch 0,7 s nach der letzten Änderung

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
    database.dart            Drift-Tabellen: Folders, Notebooks, Pages, PdfDocs, Assets (Schema v3)
    library_repository.dart  Alle Lese-/Schreibzugriffe, LibrarySnapshot für die UI
    providers.dart           Riverpod-Provider (Datenbank, Repository, Bibliotheks-Stream)
  models/
    enums.dart               Papiervorlagen, Formate, Cover-Muster, Sortierung, Farben
  features/
    library/                 Bibliothek: Shell (Seitenleiste/Tabs), Ordner-, Favoriten-,
      widgets/               Papierkorb-Ansicht, Karten, Raster, Menüs, Dialoge
    paper/paper_painter.dart Zeichnet Papiervorlagen (Vorschau, Editor, später PDF-Export)
    editor/
      editor_screen.dart     Editor-Bildschirm (Leisten + Zeichenfläche)
      editor_controller.dart Seiten, Tinte, Undo/Redo, automatisches Speichern
      tool_settings.dart     Werkzeuge, Farben, Stärken (gespeichert)
      canvas/                Zeichenfläche: Zoom/Pan, Eingabe, Seiten-Ebenen
      ink/                   Strich-Modell + Binärformat, Rendering, Radierer, Formerkennung
      elements/              Textfelder und Bilder (JSON pro Seite)
    search/                  Texterkennung (Hintergrund-Index), Suche, Suchfenster
    backup/                  Datensicherung als ZIP (Sichern/Wiederherstellen)
      toolbar/               Tab-Leiste, Werkzeugleiste, Optionsleiste, Farb-/Stärke-Panels
      pages/                 Seitenleiste mit Vorschaubildern, Vorlagen-Auswahl
      open_tabs.dart         Geöffnete Notizbücher (Tabs)
    pdf/                     PDF importieren, rastern (Web: pdf.js, iPad: nativ), exportieren
    scanner/                 Dokumentenscanner: cv/ (Erkennung, Entzerrung, Filter),
                             camera/ (Web/iPad), ui/ (Kamera, Vorschau, Ecken)
    settings/                Einstellungsblatt
  l10n/                      app_de.arb / app_en.arb (+ generierter Code in gen/)
ios/                         Xcode-Projekt (iOS 16+); AppDelegate.swift enthält die
                             Texterkennung (Vision) für die Suche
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
Bilder (Phase 4) und erkannten Handschrift-Text (Phase 5, JSON mit Zeilen und ihrer Lage
auf der Seite – damit lassen sich Treffer markieren). „Löschen“ setzt nur `deletedAt`
(Papierkorb); endgültig gelöscht wird erst aus dem Papierkorb. Eingefügte Bilder liegen
als Blob in der Tabelle `Assets` (pro Notizbuch) und werden beim Duplizieren mitkopiert.

### Pakete

| Paket | Zweck | iOS ohne Mac-Konfiguration |
|---|---|---|
| `drift`, `drift_flutter` | SQLite-Datenbank (SQLite wird per Build-Hook mitgeliefert) | ✅ |
| `flutter_riverpod` | State-Management | ✅ (reines Dart) |
| `shared_preferences`, `path_provider` | Einstellungen, Dateipfade | ✅ |
| `intl`, `flutter_localizations` | Datumsformate, Deutsch/Englisch | ✅ |
| `uuid` | IDs | ✅ (reines Dart) |
| `material_ui`, `cupertino_ui` | Widget-Bibliotheken (seit Flutter 3.47 eigene Pakete) | ✅ |
| `perfect_freehand` | Druckabhängige, geglättete Striche | ✅ (reines Dart) |
| `pdf` | PDF-Export | ✅ (reines Dart) |
| `printing` | PDF-Seiten rastern auf dem iPad (PDFKit) | ✅ |
| `file_picker` | PDF und Bilder wählen (Fotos/Dateien, ohne zusätzliche Berechtigung) | ✅ |
| `share_plus` | Teilen-Blatt / „In Dateien sichern“ | ✅ |
| `web` | Zugriff auf pdf.js in der Web-App | ✅ (nur Web) |
| `archive` | ZIP-Datei für die Datensicherung | ✅ (reines Dart) |
| `camera` | Kamera für den Dokumentenscanner (iPad) | ✅ |
| `image` | JPEG-Kodierung der Scans auf dem iPad | ✅ (reines Dart) |

Im Ordner `web/pdfjs/` liegt pdf.js (Mozilla, Apache-2.0) für die Web-App, damit
PDFs auch offline funktionieren.

Für die Handschrifterkennung wird kein Paket benötigt: Apples Vision-Framework ist
in iOS enthalten und wird über einen kleinen Kanal in `AppDelegate.swift` angesprochen
(keine zusätzlichen Berechtigungen, keine Mac-Konfiguration).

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

- Apple-Pencil-Druckstärke und Handballenerkennung (im Browser auf dem iPad meist schon nutzbar, in der echten App am zuverlässigsten)
- Echte Schreib-Latenz und 120-Hz-Darstellung (ProMotion)
- Haptik (im Browser wirkungslos)
- SF-Pro-Schrift (der Browser zeigt eine Ersatzschrift)
- Dateien-App-Integration, Teilen, Split View / Slide Over
- Handschrifterkennung/-suche (Vision, nur in der iPad-App)
- Scanner mit der echten iPad-Kamera (Blitz/Taschenlampe, Kamerawechsel, Auflösung)

## Lizenz der Gestaltung

Alle Grafiken (Cover, Ordner, Papiervorlagen, App-Icon) sind eigene, im Code erzeugte
Gestaltungen.
