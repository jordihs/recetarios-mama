## 1. Remove the importer

- [x] 1.1 Delete `frontend/lib/data/local/legacy_importer.dart` and `frontend/lib/features/transfer/legacy_import_flow.dart`
- [x] 1.2 Remove `legacyImporterProvider` from `frontend/lib/app/providers.dart`
- [x] 1.3 Remove the "Importar recetario antiguo" menu item from `frontend/lib/features/books/book_list_screen.dart`
- [x] 1.4 Remove `setChapterCover`/`setBookCover` from `frontend/lib/data/local/local_repository.dart`
- [x] 1.5 Remove the unused strings from `frontend/l10n/app_es.arb`, reword `noBooks`, regenerate localizations

## 2. Tests and data

- [x] 2.1 Delete `frontend/test/data/legacy_importer_test.dart` and drop `legacyImporter` from `frontend/test/helpers/test_database.dart`
- [x] 2.2 Update tests that assert the old empty-library text, if any (none needed: the test matches the unchanged prefix)
- [x] 2.3 Delete the `legacy/` folder

## 3. Docs and verification

- [x] 3.1 Update `README.md` (description, Data section) and `openspec/config.yaml` if needed
- [x] 3.2 Run `flutter analyze` and `flutter test --concurrency=1`
- [x] 3.3 Verify: the menu no longer offers the legacy import (widget test in `book_list_test.dart`); library backup/restore still works (`archive_service_test.dart`, incl. the real `biblioteca.recetarios`). Checked by automated tests, not by hand.
