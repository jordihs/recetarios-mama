## Why

Every feature so far ended with "hands-on check" tasks that were never recorded (spec 005 T028/T032) or had to be replaced ad hoc (the legacy-import smoke test). Several real bugs were Android-only (SQLite temp directory, file-picker content URIs) and were found by hand, late. Current automated tests are unit tests and single-screen widget tests with fake data. They cannot see navigation between screens, the real database, persistence across restarts, PDFs or Android behavior. Of the 70 scenarios in `openspec/specs/`, 20 have a test that checks them as stated, 19 are only partly covered (usually at the data layer) and 31 have none (see `inventory.md`).

## What Changes

- Add **end-to-end integration tests** (`frontend/integration_test/`) that run the real app on Windows against an isolated, throwaway data folder, covering multi-screen journeys: favorites walkthrough, back-navigation and scroll position, ordering across restarts, backup export/restore, search, delete cascades.
- Add a **platform-services seam**: file/folder pickers, save location and "open file in OS" go through one replaceable service, so tests can supply files and record what would have been opened. No user-visible change.
- Add an **isolated test bootstrap**: tests start the app with their own data folder. The current `integration_test/app_test.dart` targets the removed backend and would write into the real library; it is replaced.
- Add **PDF content checks**: generate recipe and book PDFs in tests and assert page structure and text (including accents).
- Add an **Android emulator smoke suite** in CI: app starts, a full library restores, search works, PDF generates.
- Add the missing **widget tests** for single-screen scenarios (editor tooltips, startup failure, retry, table dialog, etc.).
- CI: run integration tests on Windows for every push/PR; run the Android emulator job on `main` and on demand.
- **Process rule** in `openspec/config.yaml`: every new or modified spec scenario needs an automated test, or an explicit "manual-only" note with the reason, in the change's tasks.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `content-editing`: one scenario corrected. "Image inside a table cell" described inserting at a cursor inside a table cell, which the editor no longer allows (tables are edited in the table dialog); it now describes the dialog's "Insertar imagen aquí". Found while writing its test; no behavior change.

## Impact

- Code: `frontend/lib/main.dart` (bootstrap with injectable data folder), `frontend/lib/data/local/app_database.dart` (optional data-folder parameter), new platform-services provider used by `book_form_screen`, `chapter_form_screen`, `recipe_edit_form`, `markdown_editor`, `table_editor_dialog`, `settings_screen`, `library_transfer_flow`, `export_book_pdf`, `print_dialog`; `pdf_service` (optional uncompressed output for tests).
- Tests: new `frontend/integration_test/` suite, new PDF tests, additional widget tests; `frontend/test/helpers/` fakes.
- CI: `.github/workflows/ci.yml` gains an integration job (Windows) and an Android emulator job.
- Dev dependencies: possibly `patrol` for Android system dialogs (decided during implementation, see design).
- Docs: `README.md` (how to run each test layer), `openspec/config.yaml` (test rule).
