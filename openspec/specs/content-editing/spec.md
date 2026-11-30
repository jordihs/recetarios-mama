# content-editing Specification

## Purpose

Defines how rich content (book and chapter introductions, recipe introduction and preparation) is stored and edited, and how recipes are edited, so that one canonical document drives screen, search and print.

## Requirements

### Requirement: Rich content is a single markdown document
Each rich-content section SHALL be stored as one markdown document (CommonMark with GFM tables). Images inside content SHALL be referenced by `image://<sha256>` and resolved from the local image store.

#### Scenario: Content round-trip
- **WHEN** a section containing headings, bold text, a list, a table and an image is saved and reopened
- **THEN** all of those elements are present and render the same

### Requirement: WYSIWYG editor with source view
Editing any rich-content section SHALL open a formatted (WYSIWYG) editor by default, with a toolbar for bold, italic, section title, subtitle, bulleted list, table and image, plus an unobtrusive "Fuente" toggle to edit the raw markdown.

#### Scenario: Editor opens formatted
- **WHEN** the user starts editing a section
- **THEN** the formatted editor is shown, not the raw markdown

#### Scenario: Source edits sync back
- **WHEN** the user edits the raw markdown in "Fuente" and switches back
- **THEN** the formatted view reflects the edit

### Requirement: Images in content
Users SHALL be able to insert images into content, including into table cells. Consecutive images render as a gallery and an image's alt text renders as its caption.

#### Scenario: Image inside a table cell
- **WHEN** the user taps "Insertar imagen aquí" in a cell of the table dialog, picks an image and accepts the dialog
- **THEN** the image is placed in that cell, not elsewhere in the document

#### Scenario: Same image used twice
- **WHEN** the same image file is inserted twice
- **THEN** it is stored once and both references show it

### Requirement: Recipe edit mode
A recipe SHALL open read-only with an edit action. Edit mode SHALL show "Guardar" and "Descartar cambios"; saving persists all fields and returns to read-only, discarding restores the last saved state.

#### Scenario: Discard
- **WHEN** the user changes the title and taps "Descartar cambios"
- **THEN** the recipe shows its previous title and is read-only again

### Requirement: Unsaved recipe changes warning
Leaving a recipe in edit mode with unsaved changes SHALL ask for confirmation ("Cambios sin guardar") before discarding them.

#### Scenario: Back with unsaved changes
- **WHEN** the user presses back after editing a recipe without saving
- **THEN** a dialog offers "Seguir editando" or "Descartar"

### Requirement: Ingredients editor
Recipe ingredients SHALL be edited as groups, each with an optional heading and an ordered list of items. Users SHALL be able to add and remove groups and items, reorder items, and set an optional servings value.

#### Scenario: Add a group
- **WHEN** the user taps "Añadir grupo"
- **THEN** a new empty group is added below the existing ones

### Requirement: Book and chapter forms
The book and chapter forms SHALL let the user set the title, the presentation content (with the rich editor), a note and a cover image that can be chosen or removed.

#### Scenario: Remove cover image
- **WHEN** the user taps "Quitar imagen" and saves
- **THEN** the item no longer has a cover image

### Requirement: Table editing dialog
Tables in rich content SHALL be edited in a dialog titled "Tabla N", where the user can add a row or column, remove the last row or column, type cell text, and insert or remove images with captions inside cells. "Aceptar" applies the edit; cancelling leaves the table unchanged.

#### Scenario: Add a column
- **WHEN** the user opens a table, taps "Añadir columna" and accepts
- **THEN** the table has one more column in the document

#### Scenario: Cancel table edit
- **WHEN** the user changes cells and cancels the dialog
- **THEN** the table is unchanged

### Requirement: Source-only fallback
Content that the formatted editor cannot reproduce exactly SHALL open in the source (raw markdown) view instead, so it is never silently altered. Switching such content to the formatted view SHALL be refused with the message "Este contenido contiene estructuras que solo se pueden editar en modo fuente."

#### Scenario: Unrepresentable content
- **WHEN** a section contains markdown the formatted editor would change on save
- **THEN** the editor opens in source view and stays there when the user tries to switch

### Requirement: Recipe edit form
The recipe edit form SHALL let the user edit the title, choose or remove the recipe image, and edit the introduction, ingredients, preparation and note.

#### Scenario: Change recipe image
- **WHEN** the user chooses a new image in edit mode and saves
- **THEN** the recipe view and the recipe's card show the new image

### Requirement: Content rendering
Read-only content SHALL render level-2 headings larger than level-3 headings, bulleted lists, consecutive images as a grid, and tables with a header row and top-aligned cells. Tables wider than the screen SHALL scroll horizontally.

#### Scenario: Wide table
- **WHEN** a table has more columns than fit on a phone screen
- **THEN** it scrolls sideways instead of overflowing the page

### Requirement: Accepted image formats
Images added to content or as covers SHALL be accepted in JPEG, PNG, GIF, WebP and BMP format and stored once per distinct file content.

#### Scenario: GIF cover
- **WHEN** the user picks a GIF as a chapter cover
- **THEN** it is stored and shown on the chapter card
