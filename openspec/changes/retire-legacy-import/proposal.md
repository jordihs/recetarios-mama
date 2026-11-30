## Why

The legacy JSON format was a one-time migration path for the original family recipe collection. That collection is fully imported and now lives in the library (and in `database/biblioteca.recetarios`). Keeping the importer means maintaining code, tests, UI and 19 MB of source data for a path nobody will use again, plus three known gaps (v1 files not rejected, fallback images ignoring subchapters, images unreachable on Android) that would otherwise need fixing.

## What Changes

- **BREAKING** Remove "Importar recetario antiguo": the menu action, import flow, importer, its provider, Spanish strings and tests.
- Remove the `legacy/` folder (original JSON books, images, schema) from the repository.
- Reword the empty-library message so it no longer suggests importing an old recipe book.
- Books already imported are unaffected; they are ordinary library content.
- Library backup/restore (`.recetarios`) is unchanged, including its tolerance of old archive quirks.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `legacy-import`: retired — every requirement removed and the capability deleted.

## Impact

- Code: `frontend/lib/data/local/legacy_importer.dart`, `frontend/lib/features/transfer/legacy_import_flow.dart`, `frontend/lib/app/providers.dart`, `frontend/lib/features/books/book_list_screen.dart`, `frontend/lib/data/local/local_repository.dart` (cover helpers only used by the importer), `frontend/l10n/app_es.arb`.
- Tests: `frontend/test/data/legacy_importer_test.dart`, `frontend/test/helpers/test_database.dart`.
- Data and docs: `legacy/`, `README.md`, `openspec/config.yaml` if it mentions the format.
