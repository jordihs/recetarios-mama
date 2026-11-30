# recetarios-mama

A local, offline recipe-book manager: organize cooking recipes into books and
(nested) chapters, keep a Favorites shortlist, import the legacy JSON family
recipe collection, search everything, and print — single recipes or whole
books with cover and index — as PDF. The UI is in Spanish; all code and
documentation are in English. Current version: **1.4.0**.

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
  backup/restore, legacy JSON import, and PDF generation (`pdf` package).

Data directory: `%LOCALAPPDATA%\recetarios-mama` on Windows,
`$XDG_DATA_HOME/recetarios-mama` (or `~/.local/share/...`) on Linux, the app
documents directory on Android.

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
| `specs/001`, `specs/002` | Books, chapters, recipes, legacy import, search, PDF (originally with a Python backend) | Implemented |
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
tools are downloaded by Gradle on first build. Release APKs are currently
signed with the debug key (fine for sideloading).

CI (`.github/workflows/ci.yml`) runs analyze + tests on `main` and `NNN-*`
branches. Pushing a `v*` tag (or running the Release workflow manually)
builds the Windows installer and the Android APK and publishes a GitHub
release.

## Data

- `legacy/` — the original family recipe collection (JSON per
  `legacy/schema/recetarios-schema.json` **v2**, images under `legacy/imgs/`).
  Read-only input for the legacy importer; v1-shaped documents are rejected.
- `database/biblioteca.recetarios` — a full library export, used as a golden
  file by `archive_service_test.dart` and as the dataset to restore on a new
  device ("Importar biblioteca").

## Vendored dependency

`frontend/third_party/appflowy_editor/` is a one-line-patched copy of
appflowy_editor 6.2.0 (the published release does not compile against the
project's Flutter SDK). See `VENDORED.md` there for the patch and the
removal condition.
