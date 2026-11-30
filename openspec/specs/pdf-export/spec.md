# pdf-export Specification

## Purpose

Defines producing printable PDFs: a single recipe with optional sections, or a whole book, saved to the user's chosen folder and opened by the operating system.

## Requirements

### Requirement: Print a recipe
The recipe view's print action SHALL offer "Incluir introducción" and "Incluir imágenes" options and a cancel button. Confirming SHALL generate a PDF with title, (optional) introduction, ingredients, preparation and notes, honoring the options.

#### Scenario: Skip images
- **WHEN** the user unticks "Incluir imágenes" and confirms
- **THEN** the PDF contains the recipe text but no images

#### Scenario: Cancel
- **WHEN** the user cancels the print dialog
- **THEN** no file is written

### Requirement: Export a book
"Exportar libro a PDF" SHALL generate one PDF with a cover page (book title and presentation text), then for each top-level chapter a title page followed by that chapter's recipes, each recipe starting on a new page, in the user's order.

#### Scenario: Recipes start on new pages
- **WHEN** a book with several recipes is exported
- **THEN** every recipe begins at the top of a page

### Requirement: Output location and opening
PDFs SHALL be saved in the configured PDF folder (default: the user's home folder), named after the recipe or book title with unsafe characters removed. After saving, the app SHALL show the path and ask the OS to open the file. Failures SHALL be shown in a Spanish error dialog.

#### Scenario: Successful export
- **WHEN** a PDF is generated
- **THEN** "PDF guardado en <ruta>" is shown and the file is opened

### Requirement: Spanish text in PDFs
PDFs SHALL render Spanish characters (accents, ñ) correctly.

#### Scenario: Accented title
- **WHEN** a recipe titled "Champiñones al ajillo" is printed
- **THEN** the title appears correctly in the PDF
