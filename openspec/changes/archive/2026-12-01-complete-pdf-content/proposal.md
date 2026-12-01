# Proposal

## Why

PDFs leave out much of what the app shows. A recipe's own photo is never printed, even with "Incluir imágenes" ticked. Book PDFs only walk top-level chapters and skip any chapter without recipes of its own, so sub-chapters and everything in them are lost: 40 of the library's 88 chapters, including the two opening chapters of "LAS SETAS COMO INGREDIENTE PRINCIPAL", which hold all their content in sub-chapters. Chapter introductions, cover images and notes are never printed, and the book's presentation is squeezed onto the cover as raw markdown. The spec describes this reduced book PDF, so the gaps were never tested.

## What Changes

- **Recipe photo:** printed when images are included, floating at the right of the first page. The title and ingredient list sit to its left, and the preparation always starts below the photo's bottom edge.
- **Book cover:** the first page shows the book title and cover image. The presentation (and the book's note, if any) follows on the next page(s), formatted like recipe text (headings, bullets, images) instead of raw markdown.
- **Chapters:** every chapter is printed, including those without recipes. Its page shows the title, cover image, introduction (formatted, flowing onto more pages when long) and note.
- **Sub-chapters:** included at any depth, in the screen's order. A chapter's page is followed by each of its sub-chapters (each with its own page, recipes and deeper sub-chapters), then the chapter's own recipes.
- **Long text (found while applying):** paragraphs are split at blank lines, and text longer than a page continues on the next page. Before this, "Lasaña Boloñesa" made the whole export of its book fail ("Widget won't fit into the page").
- **Unchanged:** every recipe still starts on a new page, and books in PDFs still contain every recipe in the user's order.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `pdf-export`: new requirement "Long text spans pages"; "Print a recipe" adds the recipe photo and its placement; "Export a book" is rewritten to cover the cover page, presentation, every chapter with its introduction, cover and note, and sub-chapters in screen order.

## Impact

- Code: `frontend/lib/data/local/pdf_service.dart` (recipe page layout, book structure walk, cover and chapter pages; markdown rendering reused for presentations and introductions).
- Tests: `frontend/test/data/pdf_service_test.dart` (new tests per scenario; the text helper gains positions for layout checks).
- No data, schema, dependency or screen changes. Book PDFs get longer: about 40 more chapters' worth of pages and images in the current library.
