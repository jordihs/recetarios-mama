# Spec Delta

## MODIFIED Requirements

### Requirement: Export a book
"Exportar libro a PDF" SHALL generate one PDF with a cover page (book title and cover image), then the book's presentation and note formatted as rich text on the following pages, then the book's index, then every chapter in the user's order. Each chapter SHALL get a page with its title, cover image, formatted introduction and note, followed by its sub-chapters (recursively, same layout) and then its own recipes, each recipe starting on a new page.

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

## ADDED Requirements

### Requirement: Book index in PDFs
A book PDF SHALL contain an index titled "Índice", starting on a new page after the presentation and note and before the first chapter. It SHALL list the same entries, order and indentation as the book page's index, each with the number of the page where that chapter or recipe starts. In a PDF viewer, each entry SHALL link to that page. A book without chapters SHALL have no index.

#### Scenario: Index with page numbers
- **WHEN** a book with chapters, a sub-chapter and recipes, one of them longer than a page, is exported
- **THEN** the index starts on its own page after the presentation, lists every chapter and recipe in screen order with sub-levels indented, and each entry's page number, right-aligned at the margin whatever the title's length or indentation, is the page whose text begins with that chapter's or recipe's title

#### Scenario: Long index
- **WHEN** a book with more entries than fit on one page is exported
- **THEN** the index continues on the following pages, and every entry's page number still points at its chapter or recipe

#### Scenario: Clickable entries
- **WHEN** an index entry is clicked in a PDF viewer
- **THEN** the viewer jumps to the page where that chapter or recipe starts

#### Scenario: Book without chapters
- **WHEN** a book with no chapters is exported
- **THEN** the PDF has no index page

### Requirement: Book outline in PDFs
A book PDF SHALL carry an outline (bookmarks shown in a PDF viewer's sidebar) with an "Índice" entry first, then the same tree of chapters, sub-chapters and recipes as the index, nested by level. Each bookmark SHALL jump to its page. Entries with children SHALL be collapsed by default, so a viewer first shows only the top level.

#### Scenario: Outline tree
- **WHEN** a book with chapters, a sub-chapter and recipes is exported
- **THEN** the PDF's outline has "Índice" and the top-level chapters at its top level, each chapter's sub-chapters and recipes nested under it in screen order, and each bookmark points at the page where its item starts

#### Scenario: Outline collapsed
- **WHEN** the exported book is opened in a PDF viewer
- **THEN** every outline entry with children is marked closed, so only the top level is shown until the user expands it

### Requirement: Page numbers in book PDFs
Every page of a book PDF except the cover SHALL show its page number, centred at the bottom, counting the cover as page 1. Recipe PDFs SHALL NOT change.

#### Scenario: Numbered pages
- **WHEN** a book is exported
- **THEN** the cover has no page number, and every other page shows its own position in the file as its number
