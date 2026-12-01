# pdf-export Specification

## Purpose

Defines producing printable PDFs: a single recipe with optional sections, or a whole book, saved to the user's chosen folder and opened by the operating system.

## Requirements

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

### Requirement: Lists render with visible bullets
In PDFs, each ingredient line and each item of a bulleted list in the introduction, preparation or notes SHALL be preceded by a visible bullet mark, with wrapped lines aligned to the item text. PDFs SHALL NOT contain missing-glyph placeholders for list bullets.

#### Scenario: Bulleted lists
- **WHEN** a recipe with ingredients and a bulleted list in its preparation is printed
- **THEN** every ingredient and list item appears with a bullet mark before its text, and no missing-glyph box appears in the PDF

### Requirement: Embedded book typeface
All text in PDFs SHALL use one serif book typeface (regular and bold) embedded in the file, so PDFs look the same in any viewer and can show typographic characters beyond Latin-1, such as bullets, curly quotes, ellipses and dashes.

#### Scenario: Embedded typeface
- **WHEN** a recipe or a book is exported to PDF
- **THEN** all its text uses the embedded typeface and the file relies on no viewer-supplied font

#### Scenario: Typographic characters
- **WHEN** a recipe whose text contains “comillas”, ‘simples’, an ellipsis (…) and a dash (—) is printed
- **THEN** each of those characters appears correctly, with no missing-glyph box

### Requirement: Long text spans pages
Recipe, chapter and book text in a PDF SHALL be split into paragraphs at blank lines, and text longer than a page SHALL continue on the following page instead of preventing the PDF from being generated.

#### Scenario: Long preparation spans pages
- **WHEN** a recipe whose preparation is longer than a page (as several paragraphs, or as one single paragraph) is printed, alone or in a book
- **THEN** the PDF is generated and the preparation continues on the following page through to its last words

### Requirement: Tables in PDFs
Tables in recipe, chapter and book text SHALL print in PDFs as bordered grids, never as raw markdown. Cells SHALL show their text, including line breaks, and their images scaled to the column with captions below. A non-empty header row SHALL print in bold; an all-empty one SHALL be omitted. Tables longer than a page SHALL continue on the next page between rows. With images excluded, image cells SHALL show only their captions.

#### Scenario: Text table
- **WHEN** a recipe whose preparation contains a table with a header row and two body rows, one cell holding a line break, is printed
- **THEN** the PDF shows the header and cell texts in table order, the two lines of the broken cell as separate lines, and no markdown symbols such as "|" or "---"

#### Scenario: Empty header row
- **WHEN** a table whose header cells are all empty is printed
- **THEN** the PDF shows only its body rows, with no empty first row

#### Scenario: Photo grid
- **WHEN** a chapter introduction holding a table of three columns, each cell with a captioned image, is exported in a book
- **THEN** all three images appear side by side on one row, each with its caption

#### Scenario: Photo grid without images
- **WHEN** a recipe whose introduction holds a table of captioned images is printed with "Incluir imágenes" unticked
- **THEN** the PDF contains no images and shows each caption in its cell

#### Scenario: Long table spans pages
- **WHEN** a table with more rows than fit on one page is printed
- **THEN** the PDF is generated, the table continues on the next page, and every row appears once

#### Scenario: Wide table
- **WHEN** a table with 11 columns of single words is printed
- **THEN** all 11 columns fit within the page width and every word appears

### Requirement: Bold and italic text
Bold, italic and bold italic text SHALL print in the bold, italic and bold italic styles of the embedded typeface wherever rich text prints (paragraphs, list items, headings and table cells), and their markdown markers SHALL NOT appear in the PDF.

#### Scenario: Bold and italic in a paragraph
- **WHEN** a recipe whose preparation contains "**Pasos para preparar**", "*al dente*" and "***muy caliente***" is printed
- **THEN** each phrase prints in bold, italic and bold italic respectively, embedded in the file, and no "*" or "_" markers appear

#### Scenario: Bold in list items and table cells
- **WHEN** a bulleted list item and a table cell containing bold text are printed
- **THEN** the bold text prints in the bold style without markers

### Requirement: No blank pages
PDFs SHALL NOT contain blank pages: every page SHALL show text or an image.

#### Scenario: No blank pages
- **WHEN** recipes whose content ends at many different heights, including right at the bottom margin, are printed alone and as a book
- **THEN** no page of the PDFs is blank

### Requirement: Editor formatting in PDFs
Every formatting the content editor offers (bold, italic, section title, subtitle, bulleted list, table and image) SHALL print formatted in PDFs, so that no content written with the editor prints as markdown syntax.

#### Scenario: Content using every editor format
- **WHEN** a chapter introduction using a section title, a subtitle, bold, italic, a bulleted list, a table and an image is exported in a book
- **THEN** the PDF shows all of it formatted and contains none of the markdown markers "##", "**", "|", "---" or "!["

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
