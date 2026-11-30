# Spec Delta

## ADDED Requirements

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
