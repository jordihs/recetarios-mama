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
- **WHEN** the cursor is in a table cell and the user inserts an image
- **THEN** the image is placed in that cell, not at the end of the document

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
