# Proposal

## Why

A book's page shows only its top-level chapters as cards. To find a recipe, the owner has to open chapter after chapter, and the book PDF has no table of contents or page numbers, so a printed copy can't be searched by page either. An index generated from the book's contents solves both, and it can never go out of date because nobody edits it.

## What Changes

- **Index on the book page:**
  - **Placement:** an "Índice" section between the book's presentation (and note) and the "Capítulos" cards.
  - **Entries:** every chapter, sub-chapter and recipe of the book, in the order the screens and the PDF already use. That is each chapter, then its sub-chapters (recursively), then its own recipes.
  - **Indentation:** one step per level. A sub-chapter sits under its chapter, and a recipe one step under the chapter that holds it.
  - **Links:** tapping an entry opens that chapter or recipe.
  - **Collapsible, collapsed by default:** at first only the top-level chapters show.
    - A chapter with sub-chapters or recipes has an expand arrow that shows or hides its contents, one level at a time.
    - Tapping the title still opens the chapter.
    - What's expanded stays that way while the book page is open, including after going into a chapter or recipe and back. Opening the book again starts collapsed.
- **Generated, never edited:**
  - The index has no editing controls and is not stored. It is rebuilt from the book's contents, so adding, renaming, reordering, moving or deleting a chapter or recipe shows up in it straight away.
  - A book with no chapters shows no index.
  - Chapter pages don't get an index.
- **Index in the book PDF:**
  - **Placement:** after the presentation and note, starting on a new page and titled "Índice". The chapters follow it.
  - **Entries:** the same entries and indentation as on screen, each with the page number where that chapter or recipe starts, right-aligned with dot leaders.
  - **Links:** in a PDF viewer, clicking an entry jumps to that page.
  - **Fully expanded:** the printed index shows every level, since paper can't collapse.
- **Outline in the PDF viewer's sidebar:**
  - **Contents:** book PDFs carry an outline (bookmarks) with "Índice" first, then the same tree of chapters, sub-chapters and recipes.
  - **Collapsed by default:** viewers show only the top level at first, and each chapter can be expanded.
  - **Links:** clicking a bookmark jumps to its page.
- **Page numbers in book PDFs:**
  - **Where:** every page except the cover shows its number, centred at the bottom.
  - **Counting:** pages are counted from the cover as page 1, so the printed numbers match a PDF viewer's page counter.
  - Recipe PDFs are unchanged.

## Capabilities

### New Capabilities

### Modified Capabilities
- `library-browsing`:
  - Modified requirement "Book and chapter pages show their introduction": the book page shows its index between the introduction and the chapters.
  - New requirement "Book index": generated, indented and linked, with no index for an empty book and none on chapter pages.
  - New requirement "Collapsible index levels": collapsed by default, expandable per chapter.
- `pdf-export`:
  - Modified requirement "Export a book": the index follows the presentation.
  - New requirement "Book index in PDFs": a new page, page numbers per entry, clickable entries.
  - New requirement "Book outline in PDFs": sidebar bookmarks, collapsed by default.
  - New requirement "Page numbers in book PDFs".

## Impact

- **Data:**
  - A read-only way to list a book's tree of chapters and recipes, built on the existing chapter and recipe listings, used by both the screen and the PDF.
  - No schema or stored-data change.
- **Screens:**
  - `frontend/lib/features/chapters/chapter_list_screen.dart`: the index section on the book page.
  - A new provider for the index that refreshes whenever the existing chapter and recipe lists refresh.
  - New Spanish string "Índice".
- **PDF:** `frontend/lib/data/local/pdf_service.dart`:
  - Records the page where each chapter and recipe starts.
  - Inserts the index pages after the presentation once the chapters are laid out.
  - Adds page-number footers, and outline entries that double as link targets.
- **Tests:**
  - Widget tests for the screen.
  - PDF-layer tests for the index, page numbers and links.
  - A Windows journey step for tapping index entries.
  - Existing book-PDF tests that read titles in page order need to skip the index pages.
- **Docs:** the README architecture note mentions the generated index.
