# Tasks

## 1. Shared serialisation

- [x] 1.1 Move the book, chapter and recipe map builders, image-hash collection, row inserters, legacy helpers and `newId` from `ArchiveService` into `frontend/lib/data/local/library_json.dart`, with an optional id-remapping function on the inserters. Make `ArchiveService` use them. Verify that all existing `library-backup` unit tests (including the Python-era archive) pass unchanged.

## 2. Book and recipe files (data layer)

- [x] 2.1 Write unit tests on a real database in `frontend/test/data/item_file_service_test.dart`, and verify each fails (does not compile, or fails) before 2.2:
  - `book-recipe-exchange: Import a new book`
  - `book-recipe-exchange: Replace an existing book`
  - `book-recipe-exchange: Keep both books` (colliding ids get fresh ones; the existing book is unchanged)
  - `book-recipe-exchange: Original chapter missing`
  - `book-recipe-exchange: Chosen chapter`
  - `book-recipe-exchange: Replace a recipe` (same position, still a favourite, no duplicate)
  - `book-recipe-exchange: Keep both recipes`
  - `book-recipe-exchange: Search after import`
  - `book-recipe-exchange: Favourites after replacing a book`
  - `book-recipe-exchange: Recipe file picked as a book`
  - `book-recipe-exchange: Newer format`
  - also a round-trip check that an exported `.libro` and `.receta` hold only their own item and images, and the recipe's origin path.
- [x] 2.2 Implement `ItemFileService`:
  - `exportBook` and `exportRecipe`;
  - `readBook` and `readRecipe` (validation and Spanish errors);
  - `findBook`, `findRecipeBook`, `resolveChapterPath` and `findDuplicateRecipe` (same id, else same title);
  - `importBook` and `importRecipe` (one transaction; id remapping; replace keeps position and favourites; missing chapters created; FTS rebuilt).
  - Add `itemFileServiceProvider`. Verify the 2.1 tests pass.

## 3. Screens and flows

- [x] 3.1 Add the Spanish strings to `frontend/l10n/app_es.arb` and regenerate:
  - menu entries: "Exportar libro (.libro)", "Exportar receta", "Importar libro", "Importar receta";
  - confirmations: "Libro exportado en …", "Receta exportada en …", "Libro importado", "Receta importada en …";
  - questions: "Ya tienes el libro «…»", "Ya hay una receta «…» en este capítulo", "Reemplazar", "Conservar ambos";
  - dialog: "Libro", "Capítulo", "Capítulo original: …", "(se creará)", "Importar".
- [x] 3.2 Write the widget test `book-recipe-exchange: Book not in the library` in `frontend/test/features/transfer/import_recipe_dialog_test.dart` (no book preselected, and "Importar" disabled until one is chosen). Also test that a matched book and the "Capítulo original" option are preselected. Verify both fail before 3.3.
- [x] 3.3 Implement `features/transfer/item_transfer_flow.dart` and `ImportRecipeDialog`. Wire up:
  - the book card menu entry;
  - the recipe view toolbar button;
  - the two home menu entries;
  - provider invalidation after imports.
  - Verify the 3.2 tests and all existing widget tests pass.
- [x] 3.4 Add a Windows journey file, `frontend/integration_test/item_files_journeys.dart` (registered in `app_test.dart`), with fake save paths and picked bytes, covering:
  - `book-recipe-exchange: Export a book on desktop` (suggested name, file holds only that book);
  - `book-recipe-exchange: Export a recipe` (suggested name, origin path in the file);
  - `book-recipe-exchange: Import into the original place` (preselected; accept; recipe at the end of its chapter);
  - `book-recipe-exchange: Cancel a book import`.
  - Verify they pass on Windows.
- [x] 3.5 Add Android Patrol tests to `frontend/patrol_test/android_test.dart`:
  - `book-recipe-exchange: Export a book on Android` (file in the external files folder, path shown);
  - `book-recipe-exchange: Pick a recipe from Downloads on Android` (picked through the document picker and imported).
  - Verify they pass on the Android emulator (set `JAVA_TOOL_OPTIONS` for the loopback workaround first).

- [x] 3.6 (Found at the owner check.) Write the widget test `book-recipe-exchange: Export from the book page` in `frontend/test/features/chapters/chapter_list_test.dart`: the book page's "Exportar libro (.libro)" button asks the (fake) save dialog for "<title>.libro", and a chapter page has no such button. Verify it fails, then add the button to `ChapterListScreen`'s app bar (book page only, next to the print button), and verify the test and all widget tests pass.

## 4. Docs and verification

- [x] 4.1 Update the README architecture note: `.libro` and `.receta` files (ZIP with `libro.json` / `receta.json`, format version 1, plus images) beside `.recetarios`, sharing one serialisation.
- [x] 4.2 Run `flutter analyze`, `flutter test --concurrency=1` and `flutter test integration_test -d windows` in `frontend/` (with `PATROL_ANALYTICS_ENABLED=false`), and verify all pass.
- [x] 4.3 Owner check in the Windows app:
  - export a book and a recipe;
  - import the recipe back into its original place (directly) and into another book;
  - re-import the book with "Reemplazar" and with "Conservar ambos";
  - check favourites and search afterwards.

## Workflow follow-up

- Archive the change once the owner has checked it.
