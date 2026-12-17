# InkNotes unter Windows bauen und aufs iPad bringen

Diese Anleitung ist für Einsteiger geschrieben. Du brauchst:

- einen Windows-PC (Windows 10 oder 11)
- ein iPad oder iPhone mit iOS/iPadOS 16 oder neuer und ein USB-Kabel
- eine (kostenlose) Apple-ID
- ein kostenloses GitHub-Konto

So funktioniert es: Apple erlaubt das Kompilieren von iOS-Apps nur auf einem Mac. GitHub
stellt in „GitHub Actions“ Mac-Rechner in der Cloud bereit. Dort wird InkNotes zu einer
`.ipa`-Datei gebaut (das ist das iOS-App-Paket). Diese Datei lädst du herunter und
installierst sie mit dem Programm **Sideloadly** über deine Apple-ID auf dem iPad.

---

## Teil A: Entwicklungsumgebung einrichten (einmalig)

Teil A brauchst du nur, wenn du selbst am Code arbeiten oder die App im Browser testen
willst. **Nur zum Installieren der App reichen Teil B und C.**

### A1. Git installieren

1. Öffne <https://git-scm.com/download/win> und lade den Installer herunter.
2. Installiere mit den vorgeschlagenen Einstellungen (immer „Next“).
3. Öffne danach die **Eingabeaufforderung** (Windows-Taste, `cmd` eintippen, Enter) und prüfe:
   ```
   git --version
   ```
   Es sollte eine Versionsnummer erscheinen.
4. Name und E-Mail für Git festlegen (einmalig):
   ```
   git config --global user.name "Dein Name"
   git config --global user.email "deine@email.de"
   ```

### A2. VS Code installieren

1. Lade VS Code von <https://code.visualstudio.com/> herunter und installiere es.
   Setze im Installer den Haken bei **„Zu PATH hinzufügen“**.
2. Starte VS Code, klicke links auf das Symbol **Erweiterungen** (vier Quadrate) und
   installiere die Erweiterung **„Flutter“** (von Dart Code). Die Dart-Erweiterung wird
   automatisch mitinstalliert.

### A3. Flutter installieren

1. Öffne <https://docs.flutter.dev/get-started/install/windows> und lade das aktuelle
   **stabile** Flutter-SDK als ZIP herunter (dieses Projekt nutzt Flutter **3.50.3**).
2. Entpacke das ZIP nach `C:\src\flutter` (Ordner `C:\src` vorher anlegen).
   Nicht nach `C:\Program Files` entpacken, dort fehlen Schreibrechte.
3. Flutter zum PATH hinzufügen:
   - Windows-Taste, „Umgebungsvariablen“ eintippen und „Umgebungsvariablen für dieses
     Konto bearbeiten“ öffnen.
   - Unter „Benutzervariablen“ die Zeile **Path** auswählen, **Bearbeiten**, **Neu** und
     `C:\src\flutter\bin` eintragen. Mit OK bestätigen.
4. Eine **neue** Eingabeaufforderung öffnen und prüfen:
   ```
   flutter --version
   flutter doctor
   ```
   `flutter doctor` meldet eventuell fehlendes Android Studio oder Visual Studio. Das kannst
   du ignorieren, du brauchst beides nicht. Wichtig ist nur, dass **Chrome** gefunden wird
   (Google Chrome installieren, falls nicht vorhanden).

### A4. App im Browser testen

```
cd C:\src
git clone https://github.com/DEIN-NAME/inkwell.git
cd inkwell
flutter pub get
flutter run -d chrome
```

Chrome öffnet sich mit InkNotes. Änderungen am Code übernimmst du mit **r** (Hot Reload)
in der Eingabeaufforderung, mit **q** beendest du.

In VS Code: **Datei → Ordner öffnen** → `C:\src\inkwell`, unten rechts als Gerät „Chrome“
wählen und **F5** drücken.

**Im Browser funktioniert nicht alles wie auf dem iPad.** Nur auf dem iPad prüfen kannst du:
Apple Pencil und Druckstärke, Handballenerkennung, echte Schreib-Latenz und 120 Hz,
Haptik, die SF-Schrift, die Dateien-App, Teilen und Split View.

---

## Teil B: Projekt auf GitHub und .ipa herunterladen

### B1. Projekt auf GitHub hochladen

Das Projekt liegt bereits im GitHub-Repository `inkwell`. Wenn du Änderungen gemacht hast:

```
cd C:\src\inkwell
git add .
git commit -m "Beschreibung der Änderung"
git push
```

Beim ersten `git push` öffnet sich ein Browserfenster zur GitHub-Anmeldung.

> Für ein ganz neues Repository: Auf <https://github.com/new> ein Repository anlegen
> (ohne README), dann im Projektordner:
> ```
> git init
> git add .
> git commit -m "Erste Version"
> git branch -M main
> git remote add origin https://github.com/DEIN-NAME/inkwell.git
> git push -u origin main
> ```

### B2. Den Build starten

Der Workflow **„Build iOS (.ipa)“** (Datei `.github/workflows/build-ios.yml`) läuft
**nur, wenn du ihn startest** – Änderungen testest du vorher in der Web-App. So startest
du ihn (oder lässt ihn von Claude starten):

1. Auf GitHub im Repository oben auf den Tab **Actions** klicken.
2. Links **„Build iOS (.ipa)“** auswählen.
3. Rechts **„Run workflow“**, den gewünschten Branch auswählen und **„Run workflow“** klicken.

Ein Build dauert etwa 10 bis 20 Minuten. Ein grüner Haken heißt: fertig. Ein rotes X
heißt: Fehler. Klicke dann auf den Lauf und auf den roten Schritt, um die Fehlermeldung
zu sehen.

> **Kosten:** Für **öffentliche** Repositories ist GitHub Actions kostenlos und unbegrenzt.
> Bei **privaten** Repositories hast du 2.000 Freiminuten pro Monat, Mac-Rechner zählen
> aber 10-fach. Das reicht für etwa 10 bis 15 Builds im Monat. Danach stoppt GitHub die
> Builds bis zum Monatsende (es entstehen keine Kosten, solange du kein Zahlungslimit
> einrichtest).

### Plan B: Codemagic, falls GitHub keinen Mac zuteilt

Bei sehr neuen GitHub-Konten startet GitHub die Mac-Builds manchmal gar nicht. Der Job
bleibt dann „queued“ und wird nach etwa 15 Minuten mit „The job was not acquired by
Runner“ abgebrochen. Dann hilft Codemagic (kostenlos, 500 Mac-Minuten pro Monat):

1. Auf <https://codemagic.io/signup> mit **„Sign up with GitHub“** anmelden.
2. **„Add application“** → GitHub → das Repository auswählen → Projekttyp **Flutter App**.
3. Codemagic findet die Datei `codemagic.yaml` im Projekt automatisch. Auf
   **„Start new build“** klicken und den Workflow **„InkNotes .ipa (unsigniert)“** wählen.
4. Nach etwa 10 bis 20 Minuten steht unter **Artifacts** die Datei **InkNotes.ipa** zum
   Download bereit. Danach weiter mit Teil C.

Wenn du ein Zahlungsmittel angeben sollst: Für den kostenlosen Tarif ist das nicht nötig.

### B3. Die .ipa herunterladen

Jeder erfolgreiche Build erscheint als **Release** (rechts auf der Startseite des
Repositorys unter **Releases**, Name „InkNotes ipa-…“). Dort liegt **InkNotes.ipa**
direkt zum Download, ohne ZIP.

Alternativ über Actions:

1. Tab **Actions**, den neuesten erfolgreichen Lauf (grüner Haken) anklicken.
2. Ganz unten unter **Artifacts** auf **InkNotes-ipa** klicken. Es wird eine ZIP-Datei
   heruntergeladen (dafür musst du bei GitHub angemeldet sein).
3. Die ZIP entpacken (Rechtsklick, „Alle extrahieren“). Darin liegt **InkNotes.ipa**.

Artifacts werden 30 Tage aufbewahrt.

---

## Teil C: Mit Sideloadly aufs iPad installieren

### C1. iTunes und iCloud installieren (einmalig)

Sideloadly braucht die Apple-Treiber aus iTunes und iCloud. **Wichtig: Nicht die Versionen
aus dem Microsoft Store verwenden**, sondern die direkten Downloads von Apple:

- iTunes: <https://www.apple.com/de/itunes/> → „Andere Versionen“ → **Windows (64-Bit)**
- iCloud: Sideloadly zeigt beim ersten Start einen Link zur passenden iCloud-Version an,
  falls sie benötigt wird.

Hast du iTunes schon aus dem Microsoft Store installiert, deinstalliere es vorher.

### C2. Sideloadly installieren

1. Lade Sideloadly von <https://sideloadly.io/> herunter (Windows-Version) und installiere es.
2. Starte Sideloadly.

### C3. iPad verbinden

1. iPad entsperren und per USB-Kabel mit dem PC verbinden.
2. Auf dem iPad erscheint „Diesem Computer vertrauen?“ → **Vertrauen** und Code eingeben.
3. Optional: iTunes einmal öffnen, damit das iPad erkannt wird, danach wieder schließen.

### C4. InkNotes installieren

1. In Sideloadly oben bei **iDevice** dein iPad auswählen.
2. Die Datei **InkNotes.ipa** auf das große IPA-Symbol links ziehen (oder darauf klicken
   und die Datei auswählen).
3. Bei **Apple account** deine Apple-ID (E-Mail) eintragen.
4. Auf **Start** klicken und dein Apple-ID-Passwort eingeben. Bei aktivierter
   Zwei-Faktor-Authentifizierung kommt ein Code auf deine Apple-Geräte, den du in
   Sideloadly eingibst.
5. Warten, bis unten **„Done.“** steht. Das App-Symbol erscheint auf dem iPad.

> Sideloadly meldet die Apple-ID direkt bei Apple an, um ein kostenloses
> Entwicklerzertifikat zu erstellen. Wer das nicht mit seiner Haupt-Apple-ID machen
> möchte, kann eine zweite, kostenlose Apple-ID nur dafür anlegen.

### C5. Entwicklermodus aktivieren (einmalig, iOS/iPadOS 16+)

Beim ersten Öffnen erscheint „Entwicklermodus erforderlich“. So schaltest du ihn ein:

1. **Einstellungen → Datenschutz & Sicherheit** ganz nach unten scrollen.
2. **Entwicklermodus** antippen und einschalten.
   (Die Option erscheint erst, nachdem eine App per Sideloadly installiert wurde.)
3. Das iPad fragt nach einem Neustart → **Neustart**.
4. Nach dem Neustart erscheint ein Hinweis → **Einschalten** und Code eingeben.

### C6. Dem Entwickler-Profil vertrauen (nach jeder Neuinstallation mit neuem Zertifikat)

Beim Öffnen von InkNotes steht „Nicht vertrauenswürdiger Entwickler“:

1. **Einstellungen → Allgemein → VPN und Geräteverwaltung**.
2. Unter **Entwickler-App** deine Apple-ID antippen.
3. **„[deine Apple-ID] vertrauen“** antippen und bestätigen.

Jetzt startet InkNotes. 🎉

---

## Schnell testen ohne .ipa: InkNotes als Web-App auf dem iPad

Bei jedem Push auf `main` baut der Workflow **„Web-App (GitHub Pages)“** die
Browser-Version und veröffentlicht sie unter `https://DEIN-NAME.github.io/inknotes/`.
Sie läuft nie nach 7 Tagen ab und aktualisiert sich bei jedem Push selbst.

**Einmalig einrichten:**
1. Repository auf GitHub → **Settings** → **Pages**.
2. Bei **Source** die Option **„GitHub Actions“** wählen.
3. Im Tab **Actions** den Workflow **„Web-App (GitHub Pages)“** → **Run workflow**.
   Nach etwa 5 Minuten steht im Lauf die Adresse der Web-App.

**Auf dem iPad:**
1. Die Adresse in **Safari** öffnen.
2. **Teilen** (Quadrat mit Pfeil) → **„Zum Home-Bildschirm“** → **Hinzufügen**.
3. InkNotes über das neue Symbol starten. Es öffnet sich ohne Safari-Leisten wie eine App.

**Unterschiede zur echten App:** Die Notizen liegen im Speicher von Safari bzw. der
Web-App (nicht in der nativen App, beide sind getrennt). Handschrifterkennung (Phase 5),
Dateien-App und Teilen funktionieren nur eingeschränkt oder gar nicht. Löschst du das
Web-App-Symbol oder die Safari-Websitedaten, sind die Web-Notizen weg.

---

## Wichtig: Die App läuft nur 7 Tage

Mit einer **kostenlosen** Apple-ID ist das Zertifikat nur **7 Tage** gültig. Danach
startet die App nicht mehr. Deine Notizen sind dabei **nicht verloren**.

So verlängerst du:

- iPad wieder anschließen und in Sideloadly dieselbe .ipa (oder eine neuere) mit derselben
  Apple-ID erneut installieren. **Die App vorher nicht löschen**, sonst sind die Notizen weg.
  Beim Überinstallieren bleiben sie erhalten.
- Bequemer: In Sideloadly unter **Advanced Options** die Option **„Automatic app refresh“**
  aktivieren. Dann erneuert Sideloadly die App automatisch, wenn PC und iPad im selben WLAN
  sind und Sideloadly auf dem PC läuft (Sideloadly kann dazu im Hintergrund laufen).

Weitere Grenzen einer kostenlosen Apple-ID: höchstens 3 selbst installierte Apps
gleichzeitig und 10 neue App-IDs pro Woche.

**Tipp:** Ab Phase 5 hat InkNotes eine Backup-Funktion über die Dateien-App. Exportiere
regelmäßig ein Backup, bevor du die App neu installierst.

---

## Häufige Probleme

| Problem | Lösung |
|---|---|
| Sideloadly findet das iPad nicht | iTunes von apple.com (nicht Microsoft Store) installieren, Kabel tauschen, „Vertrauen“ bestätigen |
| „Guru Meditation“ oder Anmeldefehler in Sideloadly | Sideloadly aktualisieren, Apple-ID-Passwort prüfen, 2FA-Code eingeben; ggf. unter appleid.apple.com anmelden und Hinweise bestätigen |
| „Your maximum App ID limit has been reached“ | 7 Tage warten oder andere Apple-ID nutzen (Limit: 10 App-IDs pro Woche) |
| App stürzt sofort ab / öffnet sich nicht | Entwicklermodus (C5) und Vertrauen (C6) prüfen; nach 7 Tagen neu installieren |
| Build auf GitHub rot | Im Actions-Tab den roten Schritt öffnen und die Fehlermeldung lesen. Häufig: Tippfehler im Code, vorher lokal `flutter analyze` ausführen |
| Kein „Artifacts“-Bereich | Der Build ist noch nicht fertig oder fehlgeschlagen; du musst bei GitHub angemeldet sein |
