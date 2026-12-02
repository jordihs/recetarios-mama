# book-recipe-exchange Specification

## Purpose

Lets the user share or move a single book (`.libro` file) or a single recipe (`.receta` file) between libraries, importing it into the existing library without replacing anything else.

## Requirements

### Requirement: Export a book
"Exportar libro (.libro)", in a book's menu and on the book's page, SHALL write one `.libro` file containing that book with its chapters, sub-chapters, recipes, notes, order and every image they reference, and nothing else from the library. It SHALL be saved like the library export, through a save dialog (on Android, opening in the shared Documents folder), suggesting the book's title as the file name.

#### Scenario: Export a book on desktop
- **WHEN** the user exports the book "Arroces" on Windows
- **THEN** a save dialog suggests "Arroces.libro" and the file is written where the user chooses, holding only that book and its images

#### Scenario: Export from the book page
- **WHEN** the user opens a book and taps its "Exportar libro (.libro)" button
- **THEN** the save dialog suggests the book's title with the `.libro` extension, as from the book's menu; chapter pages have no such button

#### Scenario: Export a book on Android
- **WHEN** the user exports a book on Android and accepts the save dialog without changes
- **THEN** the `.libro` file is written to the shared Documents folder and the message names the folder and file

#### Scenario: Name already taken on Android
- **WHEN** the user exports on Android to Documents, where a file with the suggested name already exists
- **THEN** the existing file is kept, the new one is saved under a numbered name (e.g. "Cocina (1).libro"), and the message shows that name

### Requirement: Export a recipe
The recipe view's "Exportar receta" action SHALL write one `.receta` file containing that recipe and every image it references, plus its origin: its book and the path of chapters down to its own, each with its id and title. It SHALL be saved like the book export, suggesting the recipe's title as the file name.

#### Scenario: Export a recipe
- **WHEN** the user exports the recipe "Paella" from the sub-chapter "Paellas" of the chapter "Arroces" in the book "Cocina"
- **THEN** a file "Paella.receta" is written, holding the recipe, its images, and the origin "Cocina" › "Arroces" › "Paellas"

#### Scenario: Export a recipe on Android
- **WHEN** the user exports a recipe on Android and accepts the save dialog without changes
- **THEN** the `.receta` file is written to the shared Documents folder and the message names the folder and file

### Requirement: Import a book
"Importar libro" SHALL add the book of a `.libro` file to the library, with its chapters, recipes, order and images, at the end of the book list. When the library already has the same book (same id, else same title ignoring case), the user SHALL choose between "Reemplazar" (the existing book and its contents are replaced, keeping its place), "Conservar ambos" (added as a separate book) and "Cancelar" (nothing changes).

#### Scenario: Import a new book
- **WHEN** the user imports a `.libro` file whose book is not in the library
- **THEN** the book appears last in the book list with all its chapters, recipes and images, and the other books are unchanged

#### Scenario: Replace an existing book
- **WHEN** the user imports a `.libro` file of a book already in the library and chooses "Reemplazar"
- **THEN** that book shows the imported contents in its old place in the list, and no other book changes

#### Scenario: Keep both books
- **WHEN** the user imports a `.libro` file of a book already in the library and chooses "Conservar ambos"
- **THEN** the library has both the existing book, unchanged, and the imported one at the end

#### Scenario: Cancel a book import
- **WHEN** the user chooses "Cancelar" at the replace-or-keep question
- **THEN** the library is unchanged

### Requirement: Import a recipe
"Importar receta" SHALL ask where to put the recipe of a `.receta` file: a book (required) and, optionally, a chapter of that book. The book SHALL be preselected when the library has the recipe's original book (same id, else same title ignoring case). Without a chosen chapter, the recipe SHALL go to its original chapter path in the chosen book, each level matched by id, else by title, and missing levels created at the end of their parent.

#### Scenario: Import into the original place
- **WHEN** the user imports a `.receta` file whose book and chapters exist in the library
- **THEN** the dialog has that book preselected with the original chapter as the destination, and accepting adds the recipe at the end of that chapter

#### Scenario: Original chapter missing
- **WHEN** the user imports a recipe from "Cocina" › "Arroces" › "Paellas" into the book "Cocina", which has "Arroces" but no "Paellas", without choosing a chapter
- **THEN** a sub-chapter "Paellas" is created at the end of "Arroces" and the recipe is placed in it

#### Scenario: Book not in the library
- **WHEN** the user imports a recipe whose original book is not in the library
- **THEN** no book is preselected and the recipe cannot be imported until the user chooses one

#### Scenario: Chosen chapter
- **WHEN** the user picks a book and one of its chapters in the dialog
- **THEN** the recipe is added at the end of that chapter

### Requirement: Recipe already in the chapter
When the destination chapter already has the same recipe (same id, else same title ignoring case), the user SHALL choose between "Reemplazar" (the existing recipe takes the imported content, keeping its position and favourite), "Conservar ambos" (added at the end as a separate recipe) and "Cancelar" (nothing changes).

#### Scenario: Replace a recipe
- **WHEN** the user imports an updated version of a favourite recipe into its chapter and chooses "Reemplazar"
- **THEN** the recipe shows the imported content in the same position and is still a favourite, with no duplicate in the chapter

#### Scenario: Keep both recipes
- **WHEN** the user chooses "Conservar ambos"
- **THEN** the chapter has the existing recipe, unchanged, and the imported one at the end

### Requirement: Imports change nothing else
Importing a book or recipe SHALL NOT change any book, chapter or recipe other than the ones it adds, replaces or (for a recipe's missing chapters) creates. Files SHALL NOT carry favourites. A replace SHALL keep the favourites of chapters and recipes that still exist after it. Imported recipes SHALL be found by search immediately.

#### Scenario: Search after import
- **WHEN** the user imports a recipe whose preparation mentions "azafrán"
- **THEN** searching "azafrán" finds it

#### Scenario: Favourites after replacing a book
- **WHEN** a book with a favourite recipe is replaced by a `.libro` file that still contains that recipe
- **THEN** the recipe is still a favourite

### Requirement: Invalid book and recipe files are rejected
A file that is not a valid `.libro` or `.receta` archive (unreadable, missing its manifest, the wrong kind of file, or an unsupported format version) SHALL be rejected with a Spanish error message, leaving the library unchanged.

#### Scenario: Recipe file picked as a book
- **WHEN** the user picks a `.receta` file in "Importar libro"
- **THEN** "El archivo no es un libro" is shown and the library is unchanged

#### Scenario: Newer format
- **WHEN** the file declares a format version the app does not support
- **THEN** "Versión de archivo no compatible" is shown and the library is unchanged

### Requirement: Import from Android file pickers
Importing a book or recipe SHALL work with files picked through Android's document picker (content URIs), not only real file paths.

#### Scenario: Pick a recipe from Downloads on Android
- **WHEN** the user picks a `.receta` file from the Android file picker and imports it
- **THEN** the recipe is added to the library

### Requirement: Progress while importing a book
While "Importar libro" reads or adds a `.libro` file, a spinner with "Importando libro…" SHALL be shown, which the user cannot dismiss. It SHALL close before the replace-or-keep question and when the import ends, whether it succeeds or fails.

#### Scenario: Progress while importing a book
- **WHEN** the user imports a `.libro` file
- **THEN** a spinner with "Importando libro…" shows while the file is read and while the book is added, and it is gone when the confirmation or error message is shown
