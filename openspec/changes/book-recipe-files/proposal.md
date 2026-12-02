# Proposal

## Why

The only way to move content between libraries is "Exportar biblioteca" / "Importar biblioteca", which copies everything and, on import, replaces the whole library. The owner wants to share or move a single book or a single recipe, for example sending one recipe to a relative, or bringing an updated book from another device, without touching the rest of the library.

## What Changes

- **Export a book to a `.libro` file:**
  - **What's in it:** the book with all its chapters, sub-chapters, recipes, notes, order and the images they use.
  - **Where:** "Exportar libro (.libro)" in the book card's menu, and as a button on the book's page next to print (added at the owner check).
- **Export a recipe to a `.receta` file:**
  - **What's in it:** the recipe with its images, plus where it came from: the book and the chapter path (chapter › sub-chapter…), each with its id and title.
  - **Where:** a toolbar button in the recipe view.
- **Saving:** both exports use the same saving rules as the library export: a save dialog on Windows and Linux, and the app's external files folder on Android. The suggested file name is the book's or recipe's title.
- **Import a book:** "Importar libro" in the home screen's menu.
  - **No match:** the book is added at the end of the library.
  - **Same book already in the library** (same id, else same title): the user chooses "Reemplazar" (the existing book and everything in it is replaced, keeping its place in the list), "Conservar ambos" (the import is added as a separate book) or "Cancelar".
- **Import a recipe:** "Importar receta" in the home screen's menu opens a dialog to choose where it goes.
  - **Book (required):** preselected when the library has the recipe's original book (same id, else same title).
  - **Chapter (optional):** the default is the recipe's original chapter. Each level of its chapter path is matched in the chosen book (same id, else same title), and any missing level is created at the end. The user can instead pick any chapter of the book.
  - **Importing directly:** when the library has the original book and chapter, both are already selected, so importing is just "Importar".
  - **Same recipe already in the destination chapter** (same id, else same title): the user chooses "Reemplazar" (updated in place, keeping its position and favourite), "Conservar ambos" or "Cancelar".
- **What imports never touch:** nothing outside the imported or replaced item changes.
  - **Favourites:** files carry none. A replace keeps the favourites of items that still exist afterwards.
  - **Search:** it includes the imported recipes at once.
- **Invalid files:** wrong type, unreadable or unsupported version are rejected with a Spanish error, and the library is left unchanged.

## Capabilities

### New Capabilities
- `book-recipe-exchange`: exporting a single book to a `.libro` file or a single recipe to a `.receta` file, and importing them into an existing library: placement, matching against existing books, chapters and recipes, replace or keep both, and rejecting invalid files.

### Modified Capabilities

## Impact

- **Data:**
  - A new service next to `ArchiveService` (`frontend/lib/data/local/`), reusing its export and import helpers for books, chapters, recipes and images.
  - The `.libro` and `.receta` files are ZIP archives with a JSON manifest (`libro.json` / `receta.json`, format version 1) and an `images/` folder, like `.recetarios`.
  - No schema change.
- **Screens:**
  - The book card menu, the recipe view toolbar and the home screen menu.
  - A new "Importar receta" dialog (book and chapter pickers).
  - Replace-or-keep dialogs.
  - New Spanish strings.
- **Platform:** `PlatformServices.libraryExportPath` and `pickFileBytes` are reused as they are. File-type groups are added for `libro` and `receta`.
- **Tests:**
  - Unit tests on a real database for export, import and matching.
  - Widget tests for the dialogs.
  - Windows journeys for the menu flows.
  - Android Patrol tests for export location and importing from the Android file picker.
- **Docs:** the README architecture note describes the two new file types.
