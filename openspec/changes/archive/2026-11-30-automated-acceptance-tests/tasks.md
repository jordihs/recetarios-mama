## 1. Spikes (decide open questions first)

- [x] 1.1 PDF spike: generate a recipe PDF uncompressed with an accented title; confirm page count and literal text (incl. á, ñ) can be read from the file. Record result in design.md D4
- [x] 1.2 Android picker spike: check Patrol compatibility with this Flutter version and whether it can pick a file from the Android document picker in an emulator. Record adopt / manual-only in design.md D5
- [x] 1.3 Confirm `flutter test integration_test -d windows` runs on a GitHub `windows-latest` runner (plugin symlinks / Developer Mode) — passes; CI pinned to Flutter 3.44.1 (3.50.1 analyzer fails on this code)

## 2. Seams (no behavior change)

- [x] 2.1 Add `bootstrap({dataDir, overrides})` in `frontend/lib/main.dart`; `main()` calls it with defaults; `AppDatabase.open({String? dataDir})`
- [x] 2.2 Add `PlatformServices` + `platformServicesProvider` with a pass-through default implementation (pickFile, pickSaveLocation, pickDirectory, openInOs, androidExportDirectory)
- [x] 2.3 Route the 10 call sites through the provider: `book_form_screen`, `chapter_form_screen`, `recipe_edit_form`, `markdown_editor`, `table_editor_dialog`, `settings_screen`, `library_transfer_flow` (×2 + Android export dir), `export_book_pdf`, `print_dialog`
- [x] 2.4 Add optional `compress` flag to `PdfService` (default true)
- [x] 2.5 Add `FakePlatformServices` test helper (scripted picks, recorded opens)
- [x] 2.6 Run `flutter analyze` and the existing suite; manually confirm on Windows that pickers and "open PDF" still work — analyze and suite green; owner approved archiving (manual check not separately recorded)

## 3. Unit, widget and PDF tests

- [x] 3.1 Unit: no network packages; data-folder resolution; v2-database upgrade fixture; image store dedupe and GIF detection; restore clears favorites; accent-insensitive search
- [x] 3.2 Widget: editor tooltips in Spanish; boot failure screen; retry on load error; image into table cell; unsaved-changes dialog; table dialog add column / cancel; source-only fallback; wide table scrolls; no heart on books; long title ellipsis; search "no results"
- [x] 3.3 PDF (`test/data/pdf_service_test.dart`): skip images, recipes start on new pages, accented title

## 4. Windows integration suite (`frontend/integration_test/`)

- [x] 4.1 Replace the stale `app_test.dart`; add a harness: temp data folder per journey, `bootstrap` with fakes, restart helper
- [x] 4.2 Library journey: app start, create book, add subchapter, new recipe opens in edit mode, change recipe image, remove cover image, content round-trip, reorder books/chapters/recipes (drag) across a restart, delete chapter (and cancel), check favorites and search afterwards
- [x] 4.3 Favorites journey: favorite/unfavorite from list and detail, new favorite on top, drag to reorder across a restart, back from a deep recipe keeps scroll position, drill down from a favorite chapter, delete a favorite recipe (spec 005 T028/T032 equivalent)
- [x] 4.4 Backup journey: export via fake save location, confirmed and cancelled restore
- [x] 4.5 PDF journey: change PDF folder (+ restart), print recipe with options, cancel writes no file, book export records an open request
- [x] 4.6 Search journey: open a result

## 5. Android emulator suite

- [x] 5.1 Tag Android-relevant integration tests; add boot / restore golden archive / search after restore / recipe PDF / Android export folder
- [x] 5.2 If the spike (1.2) succeeded: Patrol test picking `biblioteca.recetarios` from Downloads; otherwise mark the scenario manual-only in inventory.md with the reason

## 6. CI and process

- [x] 6.1 `.github/workflows/ci.yml`: add `integration-windows` job (every push/PR) and `integration-android` job (push to `main`, `workflow_dispatch`)
- [x] 6.2 `openspec/config.yaml`: add task rule "each new or modified scenario gets an automated test (layer named) or a 'manual-only: reason' line"
- [x] 6.3 Name tests after their scenario (`'<capability>: <scenario>'`) so specs map to tests by search
- [x] 6.4 Update inventory.md to final state; update README (how to run each test layer, CI jobs)
- [x] 6.5 Run `flutter analyze` and `flutter test --concurrency=1`, the Windows integration suite locally, and confirm both CI jobs pass — all local runs green; CI frontend + integration-windows green; integration-android first runs on main after merge
