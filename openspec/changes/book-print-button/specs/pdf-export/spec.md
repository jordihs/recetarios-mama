# Spec Delta

## ADDED Requirements

### Requirement: Export a book from its page
The book page (the screen listing a book's chapters) SHALL show a print button labelled "Exportar libro a PDF" that exports the book exactly as the book menu's "Exportar libro a PDF" entry does, including the saved-path message, opening the file and the error dialog. While the export runs, the button SHALL be disabled. Chapter pages SHALL NOT show this button.

#### Scenario: Export from the book page
- **WHEN** the user opens a book and taps its print button
- **THEN** the book's PDF is generated in the PDF folder, "PDF guardado en <ruta>" is shown and the file is opened

#### Scenario: Export in progress
- **WHEN** the user taps the book page's print button and the PDF is still being generated
- **THEN** the button is disabled until the export finishes, so a second tap starts no second export

#### Scenario: Export fails from the book page
- **WHEN** the export started from the book page fails
- **THEN** a Spanish error dialog shows the error and the button is enabled again

#### Scenario: No print button on chapter pages
- **WHEN** the user opens a chapter of a book
- **THEN** the chapter page shows no "Exportar libro a PDF" button
