# recetarios-mama

A local, offline recipe-book manager: organize cooking recipes into books and
(nested) chapters, keep a Favorites shortlist, back up and restore the whole
library, search everything, and print single recipes or whole books as PDF.
The UI is in Spanish; all code and documentation are in English. Current
version: **1.7.1**.

## Architecture

A single Flutter app (`frontend/`), Riverpod + go_router, with no backend
process. Since v1.3.0 all domain logic runs in a Dart local data layer
(`frontend/lib/data/local/`):

- **SQLite** via `sqflite_common_ffi` + `sqlite3_flutter_libs` (FTS5-enabled)
  on Windows, Linux and Android. Schema is versioned (`AppDatabase._version`,
  currently 3) with incremental upgrades.
- **Images** in a content-addressed store (`<data-dir>/images/<sha256>.<ext>`).
- **Full-text search** over recipes (standalone FTS5 table kept in sync by
  the repository plus an `AFTER DELETE` trigger).
- **Library archives** (`.recetarios` ZIP: `library.json` + images) for
  backup/restore, and PDF generation (`pdf` package). PDFs embed the bundled
  Lora typeface in regular, bold, italic and bold italic
  (`frontend/assets/fonts/`, official files under the SIL OFL; see the README
  there), so they show bullets and typographic characters beyond Latin-1.
  PDFs render the formatting the content editor offers (headings, bold,
  italic, lists, tables, images).
- **Book and recipe files** for sharing single items: `.libro` (one book with
  its chapters, recipes and images) and `.receta` (one recipe, its images and
  its origin book and chapter path). Both are ZIPs with a `libro.json` /
  `receta.json` manifest (format version 1, with a `kind`) like
  `.recetarios`, and all three share one serialisation
  (`frontend/lib/data/local/library_json.dart`). Imports add to the library
  (`item_file_service.dart`); existing books, chapters and recipes are
  matched by id, else by title.
- **Book index**, generated from the book's tree of chapters, sub-chapters
  and recipes (`frontend/lib/data/book_index.dart`, never stored or edited).
  The book page shows it as a collapsible, linked list. Book PDFs print it
  after the presentation with page numbers and clickable entries, carry the
  same tree as a sidebar outline, and number every page but the cover.

Data directory: `%LOCALAPPDATA%\recetarios-mama` on Windows,
`$XDG_DATA_HOME/recetarios-mama` (or `~/.local/share/...`) on Linux, the app
documents directory on Android.

Exports (library, book, recipe) go through `PlatformServices.saveExport`
(`frontend/lib/app/platform_services.dart`): a save dialog on desktop; on
Android the system save dialog (Storage Access Framework) opening in the
shared Documents folder, through the `recetarios/export` method channel in
`MainActivity.kt`. The export is written to a temp file and copied into the
chosen document. Without a save dialog it is written straight into Documents
(MediaStore on Android 10+, the public folder with `WRITE_EXTERNAL_STORAGE`
on Android 7–9), with a numbered name if taken; never the app's private
folder.

Imports (library, book, recipe) pick through `PlatformServices.pickFilePath`:
on Android the channel's `openDocument` copies the picked document into the
app cache a buffer at a time (the `file_selector` plugin would load the whole
file into memory, too much for a 150 MB library), and the copy is deleted
afterwards. A library restore reads the ZIP from that file entry by entry
(`ArchiveService.importReplace(path)`), and image sizes come from the image
headers, so memory stays near the size of one image. Library and book
imports show a spinner while they run.

**Opening app files from the system.** A `.recetarios`, `.libro` or
`.receta` file opened outside the app is imported like a picked one: the app
reads its ZIP directory to see what it is (`detectFileKind`, by content,
not name) and runs that kind's import with its usual questions
(`OpenedFilesHandler`, around the router). The native side queues the files
on the `recetarios/open` channel (`pending` signal, `take`, and `copy` on
Android).

- **Windows:**
  - The installer registers the three extensions with the app's icon and a
    Spanish description, and uninstalling removes them. If the user once
    chose another program for one of them, Windows keeps that choice.
  - Release builds run as a single window: a second launch hands its file
    to the open window (`WM_COPYDATA`) and quits. Debug builds skip this, so
    development and test runs work while the installed app is open.
- **Android:**
  - The app is offered under "Open with" for files of any type. Each file
    manager and mail app reports these files differently (Files by Google
    doesn't call them generic binary or ZIP), so a narrower filter misses
    some. The app reads the file to see what it is; any other file gets
    "El archivo no es de Recetarios de Mamá." and nothing changes.
  - Android can't give these files an icon or tie their extension to the
    app.
  - The activity is `singleTask`, so a hand-over reaches the running app.

Rich content (book/chapter introductions, recipe introduction and
preparation) is stored as **markdown** (CommonMark + GFM tables; images as
`image://<sha256>` URIs). One canonical document feeds screen rendering, the
WYSIWYG editor (appflowy_editor with an unobtrusive raw-source view), search,
list descriptions, and PDF output.

## Specs

Spec-driven development uses [OpenSpec](https://github.com/Fission-AI/OpenSpec) (CLI: `npm install -g @fission-ai/openspec`). The current behavior of each capability is in `openspec/specs/`, in-flight changes in `openspec/changes/`, and project-wide constraints in `openspec/config.yaml`. Known gaps between the app and earlier intentions are listed in `openspec/changes/archive/2026-11-30-baseline-current-behavior/design.md`.

The spec-kit feature specs below are frozen history:

| Spec | What | Status |
|---|---|---|
| `specs/001`, `specs/002` | Books, chapters, recipes, legacy import, search, PDF (originally with a Python backend) | Implemented; legacy JSON import since retired |
| `specs/003-content-editing-ordering` | Markdown content model, ordered v2 legacy import, WYSIWYG editor | Implemented; reset flow replaced by a silent wipe of pre-v2 data |
| `specs/004-dart-local-data-layer` | Python backend replaced by Dart/sqflite (v1.3.0), Android support | Implemented (plan only, outcome noted at its top) |
| `specs/005-favorites` | Favorites for chapters/recipes, drag-and-drop reordering (v1.4.0) | Implemented; manual walkthrough not recorded |

Each has a "Post-implementation changes" note where the shipped code differs
from what was specified.

## Development

The Flutter SDK lives at `C:\soft\flutter\bin` (not on PATH on the dev
machine).

```powershell
cd frontend
flutter pub get
flutter analyze
flutter test --concurrency=1
flutter run -d windows
```

Run the test suite serialized (`--concurrency=1`): with parallel test
isolates the sqflite FFI global factory is contended and the run can hang.

### Test layers

Every scenario in `openspec/specs/` has an automated test named
`'<capability>: <scenario>'` (see the scenario inventory in
`openspec/changes/archive/2026-11-30-automated-acceptance-tests/inventory.md`).

- **Unit, PDF and widget tests** (`frontend/test/`): `flutter test --concurrency=1`.
  Widget tests fake their data with Riverpod overrides; they must not touch
  the real database (FakeAsync deadlocks on the SQLite FFI isolate).
- **End-to-end on Windows** (`frontend/integration_test/`): the real app on a
  throwaway data folder, with OS dialogs replaced by `FakePlatformServices`.
  Never touches your real library.

  ```powershell
  cd frontend; flutter test integration_test -d windows
  ```

  All journeys run from `app_test.dart`; on Windows, Flutter can only launch
  the app once per run, so don't add more `*_test.dart` files there.
- **Android** (`frontend/patrol_test/`, [Patrol](https://patrol.leancode.co)):
  drives Android's real document picker. Needs a running x86_64 emulator
  (API 34) or a device, and `patrol_cli` (`dart pub global activate patrol_cli`).

  ```powershell
  adb push database/biblioteca.recetarios /sdcard/Download/
  adb push frontend/patrol_test/Paella.receta /sdcard/Download/
  cd frontend; $env:PATROL_ANALYTICS_ENABLED = "false"; patrol test -t patrol_test/android_test.dart
  ```

If Android builds fail with "Unable to establish loopback connection", Java
can't create its socket files in `%TEMP%` on that machine: set
`$env:JAVA_TOOL_OPTIONS = "-Djdk.net.unixdomain.tmpdir=C:\Temp\jx"` (create the
folder first) and run `android\gradlew --stop` before building.

## Building

```powershell
.\build\build-windows.ps1                  # flutter build windows → dist\recetarios-mama\
.\build\build-windows.ps1 -BuildInstaller  # + Inno Setup installer → dist\recetarios-mama-setup.exe
```

```powershell
cd frontend; flutter build apk --release   # → build\app\outputs\flutter-apk\
```

Windows needs Visual Studio with the C++ desktop workload and Developer Mode
enabled (plugin symlinks). Android needs the Android SDK; the NDK and build
tools are downloaded by Gradle on first build.

### Android signing

Every release APK, local or from the Release workflow, is signed with one
release key. Android installs an update only if it carries the same key as the
installed app; otherwise it says "the app was not installed".

- **The key** is `recetarios-release.jks`, kept outside the repository. It was
  made once with
  `keytool -genkeypair -v -keystore <path>\recetarios-release.jks -keyalg RSA -keysize 4096 -validity 36500 -alias recetarios`.
  Keep a backup of the file and its passwords outside this PC.
- **Locally**, `frontend/android/key.properties` (git-ignored, never commit it)
  points to it:
  ```properties
  storeFile=C:/path/to/recetarios-release.jks
  storePassword=...
  keyAlias=recetarios
  keyPassword=...
  ```
  Without this file a release build fails with "Falta la clave de firma de
  Android"; debug builds and the emulator tests don't need it.
- **On GitHub**, the Release workflow writes that file from four repository
  secrets: `ANDROID_KEYSTORE_BASE64` (the key file, from
  `[Convert]::ToBase64String([IO.File]::ReadAllBytes('<path>'))`),
  `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`.
- **The check:** `frontend/android/release-cert-sha256.txt` holds the key's
  certificate SHA-256 (public; anyone can read it from an APK). The Release
  workflow refuses to publish an APK signed with any other key.
- **If the key is lost**, a new one works, but every phone has to uninstall
  the app once more: export the library first and import it afterwards. The
  same applies once when moving from the old debug-signed APKs to this key.

Flutter is pinned at **3.44.1** locally, in CI and in the Release workflow;
upgrade it deliberately, as its own change. The Android build uses Gradle
9.3.1 (the minimum newer Flutter requires) with AGP 9 and built-in Kotlin
still off (`android.builtInKotlin=false`): Flutter 3.44.1's Gradle plugin
applies `kotlin-android` to plugins itself, which AGP rejects when built-in
Kotlin is on. Turn it on together with the Flutter upgrade. The only plugin
left that applies KGP itself is `patrol` (tests only); the vendored editor's
KGP plugins were removed (`frontend/third_party/appflowy_editor/VENDORED.md`).

CI (`.github/workflows/ci.yml`) runs analyze + tests on `main` and `NNN-*`
branches; the Android suite is retried once, because the test orchestrator
occasionally loses a test. Pushing a `v*` tag (or running the Release
workflow manually) builds the Windows installer and the Android APK and
publishes a GitHub release. Before each release, raise the version in
`frontend/pubspec.yaml`, including the `+N` build number (Android's version
code): Android refuses an update with a lower one.

## Data

- `database/biblioteca.recetarios` — a full library export, used as a golden
  file by `archive_service_test.dart` and as the dataset to restore on a new
  device ("Importar biblioteca").

## Vendored dependency

`frontend/third_party/appflowy_editor/` is a one-line-patched copy of
appflowy_editor 6.2.0 (the published release does not compile against the
project's Flutter SDK). See `VENDORED.md` there for the patch and the
removal condition.
