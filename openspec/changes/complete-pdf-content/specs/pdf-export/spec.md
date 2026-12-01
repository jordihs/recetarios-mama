# Spec Delta

## ADDED Requirements

### Requirement: Long text spans pages
Recipe, chapter and book text in a PDF SHALL be split into paragraphs at blank lines, and text longer than a page SHALL continue on the following page instead of preventing the PDF from being generated.

#### Scenario: Long preparation spans pages
- **WHEN** a recipe whose preparation is longer than a page (as several paragraphs, or as one single paragraph) is printed, alone or in a book
- **THEN** the PDF is generated and the preparation continues on the following page through to its last words

## MODIFIED Requirements

### Requirement: Print a recipe
The recipe view's print action SHALL offer "Incluir introducción" and "Incluir imágenes" options and a cancel button. Confirming SHALL generate a PDF with title, (optional) introduction, ingredients, preparation and notes, honoring the options. When images are included and the recipe has a photo, the photo SHALL float at the right of the first page, with the title and ingredients to its left, and the preparation SHALL start below the photo.
#### Scenario: Skip images
- **WHEN** the user unticks "Incluir imágenes" and confirms
- **THEN** the PDF contains the recipe text but no images

#### Scenario: Cancel
- **WHEN** the user cancels the print dialog
- **THEN** no file is written

#### Scenario: Recipe photo beside the ingredients
- **WHEN** a recipe with a photo is printed with "Incluir imágenes" ticked
- **THEN** the photo appears on the right half of the first page, the title and ingredients appear to its left, and the preparation begins below the bottom of the photo

### Requirement: Export a book
"Exportar libro a PDF" SHALL generate one PDF with a cover page (book title and cover image), then the book's presentation and note formatted as rich text on the following pages, then every chapter in the user's order. Each chapter SHALL get a page with its title, cover image, formatted introduction and note, followed by its sub-chapters (recursively, same layout) and then its own recipes, each recipe starting on a new page.

#### Scenario: Recipes start on new pages
- **WHEN** a book with several recipes is exported
- **THEN** every recipe begins at the top of a page

#### Scenario: Chapter without recipes
- **WHEN** a book whose first chapter has an introduction and sub-chapters but no recipes of its own is exported
- **THEN** that chapter's title and introduction appear in the PDF, followed by its sub-chapters and their recipes

#### Scenario: Sub-chapters in screen order
- **WHEN** a chapter has sub-chapters (one of them with its own sub-chapter) and recipes of its own
- **THEN** the PDF shows the chapter, then each sub-chapter with its recipes and nested sub-chapters, then the chapter's own recipes, in the order the screen lists them

#### Scenario: Chapter page content
- **WHEN** a chapter with a cover image, an introduction containing a heading and a bulleted list, and a note is exported in a book
- **THEN** its page shows the title, the cover image, the introduction formatted (no markdown symbols such as "##") and the note

#### Scenario: Book cover and presentation
- **WHEN** a book with a cover image and a markdown presentation is exported
- **THEN** the first page shows the title and the cover image, and the presentation appears formatted on the following page, without markdown symbols
