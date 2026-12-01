# Tasks

## 1. The book tree

- [x] 1.1 Add `frontend/lib/data/book_index.dart` with `BookIndexEntry` (kind, id, chapterId, title, depth) and `buildBookIndex(bookId, {listChapters, listRecipes})`, which walks each chapter, then its sub-chapters recursively, then its own recipes. Write the unit test `book index: walk order and depths` (three levels, recipes at several levels, empty book) in `frontend/test/data/book_index_test.dart`, and verify it passes.

## 2. Index on the book page

- [x] 2.1 Write the widget tests in `frontend/test/features/chapters/chapter_list_test.dart`, overriding the chapter and recipe list providers. Verify each fails on the current code.
  - `library-browsing: Open a book`: presentation, then "Índice", then the "Capítulos" heading, in vertical order.
  - `library-browsing: Indented entries in order`: after expanding "Setas" and "Boletus", the four titles appear in order, and each entry's left edge is further right than its parent's.
  - `library-browsing: No index without chapters`: there is no "Índice" for a book without chapters or on a chapter page.
  - `library-browsing: Collapsed by default`: only top-level chapters show, and only chapters with contents have a "Desplegar" button.
  - `library-browsing: Expand and collapse`: expanding shows one level at a time. Collapsing the chapter hides all levels under it, and re-expanding restores the expanded sub-chapter.
- [x] 2.2 Add `bookIndex` ("Índice"), `expand` ("Desplegar") and `collapse` ("Plegar") to `frontend/l10n/app_es.arb` and regenerate the localizations. Build the index in the widget with `walkBookIndex` over `ref.watch` of `chapterListProvider` and `recipeListProvider` (a provider built on them broke on returning to the page; see design). Add the `_BookIndex` section to `ChapterListScreen` (book page only, between the introduction and "Capítulos"):
  - indented `InkWell` rows that push the chapter or recipe route;
  - a set of expanded chapter ids, empty at first;
  - an expand/collapse `IconButton` on chapters with contents.
  - Verify the 2.1 tests and the existing chapter-list tests pass.
- [x] 2.3 Add a Windows journey to `frontend/integration_test/library_journeys.dart`, named `library-browsing: Open a chapter from the index, Open a recipe from the index, Index follows the contents, Reopening the book`:
  - expand a chapter, tap a sub-chapter's title, check its page opens, go back;
  - expand down to a recipe, tap its title, and check its view opens;
  - rename the recipe, go back, and check the levels are still expanded and the index shows the new title;
  - go back to the book list, reopen the book, and check the index is collapsed.
  - Verify it passes on Windows.

## 3. Index and page numbers in the book PDF

- [x] 3.1 In `frontend/test/data/pdf_service_test.dart`, extend the `_Pdf` helper with each page's link annotations (destination page) and with the document outline (title, depth, destination page and `/Count` of each item, from `/Outlines` `/First` `/Next`). Write the PDF-layer tests below and verify each fails on the current code.
  - `pdf-export: Index with page numbers`: one recipe spans two pages. Each entry's number is the page whose text starts with that title, the index starts on a new page after the presentation, and deeper entries start further right.
  - `pdf-export: Long index`: 120 recipes; the index spans several pages, and every number is still right.
  - `pdf-export: Clickable entries`: each entry's link points at its page.
  - `pdf-export: Book without chapters`: there is no "Índice".
  - `pdf-export: Numbered pages`: the cover has no number, and every other page's bottom run is its 1-based position.
  - `pdf-export: Outline tree`: the top level is "Índice" plus the top-level chapters, with the sub-chapters and recipes nested in order, each pointing at its start page.
  - `pdf-export: Outline collapsed`: every outline item with children has a negative `/Count`.
- [x] 3.2 Implement in `PdfService`:
  - lay out the chapters and recipes in `buildBookIndex` order, recording each one's start page and wrapping its title in `pw.Outline(level: depth)`;
  - give the index heading `pw.Outline('Índice', level 0)`;
  - count the index pages in a throwaway document and insert the index after the opening (`addPage(index:)`), with dot leaders, indentation, page numbers and `pw.Link`s;
  - add the page-number footer to book sections and chapter title pages, but not to the cover or to recipe PDFs.
  - Verify the 3.1 tests pass.
- [x] 3.3 Update the existing book-PDF tests that read titles in page order (`Sub-chapters in screen order`, `Chapter without recipes`, `Recipes start on new pages`, `Book cover and presentation`, `No blank pages`) to skip the index pages and ignore lone page-number runs. Verify that all PDF tests pass and that `Embedded typeface` still holds.

## 4. Docs and verification

- [x] 4.1 Update the README architecture note: the book page (collapsible) and the book PDF (printed index and sidebar outline) carry an index generated from the book's tree, and book PDFs are page-numbered.
- [x] 4.2 Run `flutter analyze`, `flutter test --concurrency=1` and `flutter test integration_test -d windows` in `frontend/` (with `PATROL_ANALYTICS_ENABLED=false`), and verify all pass.
- [x] 4.3 Owner check:
  - open "LAS RECETAS DE MAMA" and "LAS SETAS COMO INGREDIENTE PRINCIPAL" in the Windows app, expand and collapse the index, and use its links;
  - export both books, and check that the index follows the presentation, its page numbers match the printed page numbers, and clicking entries jumps to them;
  - check that the viewer's sidebar outline starts collapsed and jumps to each item.

## Workflow follow-up

- Archive the change once the owner has checked it.
