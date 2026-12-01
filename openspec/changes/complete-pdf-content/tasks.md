# Tasks

## 1. Test helper

- [x] 1.1 Extend `_Pdf` in `frontend/test/data/pdf_service_test.dart` with per-page text runs (decoded text plus `Td`/`Tm` position) and image placements (`cm` matrix before `Do`), in document order; verify all existing PDF tests still pass

## 2. Recipe photo

- [x] 2.1 Write the PDF-layer test `pdf-export: Recipe photo beside the ingredients` (photo in the right half; title and ingredients to its left; first preparation line below the photo; a 40-ingredient recipe with a photo also builds) and verify it fails on the current code
- [x] 2.2 In `_buildRecipePage`, when images are included and the recipe has a photo, render the title and ingredients beside the photo (two-column row, photo about 200 pt wide and at most about 260 pt tall), with introduction, preparation and notes below; ingredients over 30 lines flow below the row; verify the new test, `pdf-export: Skip images` and the other PDF tests pass

## 3. Book structure

- [x] 3.1 Write the PDF-layer tests `pdf-export: Chapter without recipes`, `pdf-export: Sub-chapters in screen order`, `pdf-export: Chapter page content` and `pdf-export: Book cover and presentation`, and verify each fails on the current code
- [x] 3.2 Rewrite `buildBookPdf`: title + cover image page; presentation and note as formatted rich text on following pages; recursive chapter walk through `listChapters`/`listRecipes` (chapter section with title, cover, formatted introduction and note; then sub-chapters; then own recipes); verify the four new tests and `pdf-export: Recipes start on new pages` pass

## 3b. Long text (found by a smoke export of the real library)

- [x] 3b.1 Write the PDF-layer test `pdf-export: Long preparation spans pages` (many paragraphs; one paragraph taller than a page; also inside a book) and verify it fails on the current code ("Widget won't fit into the page")
- [x] 3b.2 In `_markdownToPdf`, end a paragraph at each blank line and render paragraphs with `TextOverflow.span`; verify the new test and all PDF tests pass, and that every book of the real library exports (throwaway smoke test, deleted afterwards)

## 4. Verification

- [x] 4.1 Run `flutter analyze`, `flutter test --concurrency=1` and `flutter test integration_test -d windows` (its PDF journey exports a book) in `frontend/` and verify all pass
- [x] 4.2 Owner prints "Canelones rellenos de llenegas y ajos frescos" with images and exports "LAS SETAS COMO INGREDIENTE PRINCIPAL" from the Windows app, and confirms the photo layout, the opening chapters with their sub-chapters, chapter covers and introductions, and the formatted presentation

## Workflow follow-up

- Archive the change once the owner has checked the PDFs.
- Owner check passed (2026-12-01). Tables in presentations/introductions still print as raw markdown (a non-goal here); owner chose a separate change, `pdf-tables`.
