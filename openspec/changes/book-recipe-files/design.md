# Design

## Context

**`ArchiveService`** (`frontend/lib/data/local/archive_service.dart`) writes and restores `.recetarios` files: a ZIP with `library.json` (format version 2) and `images/<sha256>.<ext>`.
- **Export:** `_exportBooks` → `_exportChapters` → `_exportRecipes` produce nested maps, and `_collectImageHashes` gathers cover, recipe and inline `image://` hashes.
- **Restore:** it inserts from those maps (`_importChapters`, `_importRecipes`), keeping ids, with legacy tolerance (`children`, `"None"` images, old ingredient text). It deletes everything first, then rebuilds FTS.

**Platform and flows.**
- **`PlatformServices`:** `libraryExportPath(suggestedName, types)` (save dialog on desktop, external files folder on Android) and `pickFileBytes(types)` (bytes, so Android content URIs work). Integration tests replace both with fakes.
- **Flows:** `features/transfer/library_transfer_flow.dart` holds the library export and import flows.
- **Entry points:** the home menu in `book_list_screen.dart` holds "Exportar biblioteca" and "Importar biblioteca". The book card menu already has "Exportar libro a PDF".
- **Recipe view:** its toolbar has favourite, print, edit and delete.

**Schema.**
- **Cascades:** chapters (`book_id`, `parent_chapter_id`) and recipes (`chapter_id`) cascade on delete, and so do `favorite_recipes` and `favorite_chapters`.
- **Ids:** they are UUIDs, kept by export and restore, so a library restored from a backup shares ids with the original.

## Goals / Non-Goals

**Goals:**
- One shared serialisation of books, chapters, recipes and images for `.recetarios`, `.libro` and `.receta`, so the three can't drift.
- Imports that validate fully before writing, and write in one transaction.
- Matching against existing items done in the data layer, testable on a real database, with the screens only presenting choices.

**Non-Goals:**
- Exporting or importing a single chapter, or several recipes in one file.
- Merging a book chapter by chapter. Replace swaps the whole book.
- Sharing through other apps (Android share sheet, email). The user moves the file.
- Carrying favourites in files.

## Decisions

**Shared serialisation.** The map builders, image-hash collection, map-to-row inserters and their legacy helpers move from `ArchiveService` into `frontend/lib/data/local/library_json.dart`. That file holds `exportBook`, `exportChapter`, `exportRecipe`, `collectImageHashes`, `insertChapters` and `insertRecipe`, and `newId`.
- **Restore unchanged:** `ArchiveService` calls them with the same results, and its existing tests and the Python-era archive test guard that.
- **Remapping:** the inserters take an optional id-remapping function (below).

**File formats.** Both are ZIP archives like `.recetarios`, with an `images/` folder holding only the images the item references.
- **`.libro`:** `libro.json` is `{"format_version": 1, "kind": "libro", "book": <book map as in library.json>}`.
- **`.receta`:** `receta.json` is `{"format_version": 1, "kind": "receta", "origin": {"book": {"id", "title"}, "chapters": [{"id", "title"}, …]}, "recipe": <recipe map>}`. `origin.chapters` runs from the top-level chapter down to the recipe's own.
- **Why separate kinds:** a `kind` field and a distinct manifest name let the app tell a recipe file from a book file and say so, rather than failing obscurely.

**`ItemFileService`** (`frontend/lib/data/local/item_file_service.dart`) is constructed like `ArchiveService`.
- **`exportBook(bookId, path)` and `exportRecipe(recipeId, path)`** write the files.
- **`readBook(bytes)` / `readRecipe(bytes)`** parse and validate, returning a `BookFile` / `RecipeFile` (manifest data plus image bytes) or throwing `ArchiveException` with a Spanish message:
  - "El archivo no es un libro" or "El archivo no es una receta" for the wrong kind or manifest;
  - "Versión de archivo no compatible: N" for an unsupported version;
  - "Archivo dañado" for a ZIP or JSON that can't be read.
  - Nothing is written before validation succeeds.
- **`findBook(BookFile)` / `findRecipeBook(RecipeFile)`:** the existing book that matches, if any.
- **`resolveChapterPath(bookId, origin.chapters)`:** the deepest existing chapter on the path, plus the titles still missing below it.
- **`findDuplicateRecipe(chapterId, RecipeFile)`:** the matching recipe in a chapter, if any.
- **`importBook(BookFile, {String? replaceBookId})` and `importRecipe(RecipeFile, {bookId, chapterId, String? replaceRecipeId})`:** do the writing. With no `chapterId`, the recipe goes to the original path, creating missing chapters.
- **Two steps:** the flows call the read and find methods, ask the user, then call the import method.
- **Alternative considered:** one call with callbacks for the questions. Rejected because it mixes UI into the data layer and makes the questions hard to test.

**Matching.** The rule is "same id, else same title". Titles are compared trimmed and lower-cased, with accents kept, because "Paella" and "Paellá" are different titles.
- **Books:** matched among all books.
- **Chapter path:** matched level by level among the children of the previous match. The top level is the chosen book's top-level chapters.
- **Duplicate recipe:** matched among the destination chapter's recipes. A chapter created by this import has none.
- **Several title matches:** the first in screen order wins.

**Ids on insert.** An imported item keeps its file id unless that id is already used in the library, in which case it gets a fresh one. References (parent and chapter ids) are remapped consistently through a map built before inserting.
- **Why keep ids:** kept ids are what let a later re-import of the same file match by id, even after renames.
- **Replace book:** the existing book is deleted first (in the same transaction), so its own ids count as free.
- **Keep both:** the import collides with the existing copy, so its colliding ids are fresh and the existing copy keeps its own.

**Book import.**
- **Adding:** done in one transaction. The image files are ingested (content-addressed, idempotent), the remapped book is inserted with `position = max + 1`, and FTS is rebuilt.
- **Replace:**
  - Read the replaced book's position, and the ids of its favourite chapters and recipes (with their favourite positions).
  - Delete the book; cascades remove its contents and favourites.
  - Insert the import at that position.
  - Re-insert the favourite rows whose ids exist again.
- **Keep both:** adds the copy at the end with the same title. The owner can rename it.

**Recipe import.**
- **Adding:** in one transaction, the missing chapters of the path are created (each at the end of its parent), then the recipe is inserted at the end of its chapter.
- **Replace:** an `UPDATE` of title, image, introduction, ingredients, preparation and note on the existing row. Its id, chapter, position and favourite stay as they are.
- **Afterwards:** FTS is rebuilt and images ingested as for books.

**Flows and screens.** They live in `frontend/lib/features/transfer/item_transfer_flow.dart`, mirroring `library_transfer_flow.dart`.
- **Export book:** a new entry in the book card menu, "Exportar libro (.libro)", next to "Exportar libro a PDF". It suggests `<sanitised title>.libro` through `libraryExportPath` with an `XTypeGroup(label: 'Libro', extensions: ['libro'])`, and shows "Libro exportado en <ruta>".
- **Export recipe:** a toolbar `IconButton` in the recipe view (`Icons.ios_share`, tooltip "Exportar receta") next to print. It suggests `<title>.receta`.
- **Import book:** in the home menu, under "Importar biblioteca". It picks bytes, reads the file, and on a match shows an `AlertDialog`: "Ya tienes el libro «X»", with "Cancelar", "Conservar ambos" and "Reemplazar". Then it imports, invalidates the book list, chapter, recipe and favourite providers, and shows "Libro importado".
- **Import recipe:** in the home menu. It picks bytes, reads the file, then shows `ImportRecipeDialog`:
  - a book `DropdownButtonFormField`, preselected with the match, and disabling "Importar" until a book is chosen;
  - a chapter `DropdownButtonFormField`. Its first option is "Capítulo original: Arroces › Paellas", with "(se creará)" when part of the path is missing, then every chapter of the chosen book as an indented path.
  - **Before importing:** a duplicate check on the destination shows the replace-or-keep dialog ("Ya hay una receta «X» en este capítulo").
  - **Afterwards:** it imports, invalidates the providers, and shows "Receta importada en <libro> › <capítulo>".
- **Sanitising names:** file names drop characters invalid on Windows, as the PDF export already does.

## Risks / Trade-offs

- [Title matching picks the wrong book when two share a title] → The first in screen order wins, and the user still sees and can change the book in the recipe dialog. For books, the question names the book.
- [Keep both leaves two books with the same title] → Accepted. The owner can rename one, and a later import asks again.
- [Refactoring `ArchiveService` could change restore behaviour] → The existing archive tests (format checks, legacy Python archive, favourites cleared) must pass unchanged, and they run before any new code builds on the shared file.
- [Android file pickers may not filter by unknown extensions] → It's the same as `.recetarios` today. Reading validates the kind, so a wrong pick gives a clear error.
- [FTS rebuilt on every import] → It takes a few hundred milliseconds for the current library. That's acceptable for an occasional manual action, and it reuses the existing, tested path.
