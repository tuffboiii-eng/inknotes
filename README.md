# Inkwell

A SwiftUI + PencilKit note-taking app: notebooks, Apple Pencil handwriting, paper
templates, and PDF import/annotation/export. Built on Windows with no local Mac — see
below for how that works.

## Stack

- SwiftUI, iOS 17+
- PencilKit for handwriting (`PKCanvasView`, `PKDrawing`)
- PDFKit for PDF import/render/export
- `FileManager` + `Codable` JSON for local persistence (no CloudKit/iCloud yet)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) generates the `.xcodeproj` from
  [`project.yml`](project.yml) — nothing generated is committed

## Building without a Mac

Xcode only runs on macOS, so this repo leans on **GitHub Actions' macOS runners** as the
compiler and test device. See [`.github/workflows/ios-build.yml`](.github/workflows/ios-build.yml).
On every push it:

1. Installs XcodeGen and runs `xcodegen generate`
2. Runs `xcodebuild` targeting the iOS **Simulator**, unsigned (`CODE_SIGNING_ALLOWED=NO`)
   — no Apple Developer account needed for this step
3. Boots an iPad simulator, installs, and launches the built app
4. Screenshots it and uploads the image as a workflow artifact

Check a run's result and grab the screenshot with:

```bash
gh run list --limit 5
gh run watch <run-id>
gh run download <run-id> -n simulator-screenshots
```

### If you do get access to a Mac

Everything here works locally too:

```bash
brew install xcodegen
xcodegen generate
open Inkwell.xcodeproj
```

Then `Cmd+R` in Xcode. Pick an iPad simulator for the closest match to the real
experience, or a physical iPad (Settings → General → VPN & Device Management to trust the
dev certificate) for actual Apple Pencil input — the Simulator has no pencil hardware.

## Project layout

```
Sources/
  InkwellApp.swift          @main entry point
  Models/                   Folder, Notebook, Page, PaperTemplate
  Storage/                  StorageManager (disk I/O), LibraryStore (app state)
  Drawing/                  PencilKit bridge, tool palette, paper rendering
  PDF/                      import, PDF-as-background, flattened export
  Views/                    shelf, notebook cover, page editor
```

## On-disk data format

```
Documents/
  library.json                     folders + notebook index (metadata only)
  Notebooks/<notebookID>/
    notebook.json                  title, cover, page order, per-page template
    pages/<pageID>.drawing         PKDrawing.dataRepresentation()
    source.pdf                     present only for PDF-imported notebooks
```

## Known gaps (see the plan for the full list)

- No handwriting-to-text search
- No iCloud/CloudKit sync — local only
- No app icon / launch screen assets yet
- Not signed or submitted to the App Store — that needs a paid Apple Developer account,
  a distribution cert + provisioning profile, and an App Store Connect API key, all of
  which *can* be scripted from Windows via CI secrets, but is a deliberately separate
  next phase from getting the app itself built and running.
