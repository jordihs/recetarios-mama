# Tasks

## 1. Tests first

- [x] 1.1 Write the PDF-layer tests `pdf-export: Text table`, `pdf-export: Empty header row`, `pdf-export: Photo grid`, `pdf-export: Photo grid without images`, `pdf-export: Long table spans pages` and `pdf-export: Wide table` in `frontend/test/data/pdf_service_test.dart`, and verify each fails on the current code
- [x] 1.2 Extend `_Run` in the test helper with the active font's base name (from `Tf` and the font resources), then write the PDF-layer tests `pdf-export: Bold and italic in a paragraph`, `pdf-export: Bold in list items and table cells` and `pdf-export: Content using every editor format`, and verify each fails on the current code

## 2. Tables in `_markdownToPdf`

- [x] 2.1 Detect table blocks (consecutive `|` lines whose second line is a delimiter) and parse them with `TableData.fromMarkdown`; blocks without a delimiter stay paragraph text
- [x] 2.2 Build a bordered `pw.Table` over the content width with top-aligned padded cells, a bold shaded header row (dropped when all its cells are empty; repeated on page breaks), and type size and column widths measured from each column's longest word (largest size from 12 pt down to 7 pt that fits; widths in proportion to need)
- [x] 2.3 Render cell content: text with line breaks; each `image://` image scaled to the column width (max 200 pt high) with its caption below; captions only when images are excluded; missing files skipped. Verify the six table tests and all existing PDF tests pass

## 3. Bold and italic

- [x] 3.1 With the owner's go-ahead, download `Lora-Italic.ttf` and `Lora-BoldItalic.ttf` (official static v3.021, cyrealtype/Lora-Cyrillic `fonts/ttf/`, unmodified) into `frontend/assets/fonts/`; declare them in `pubspec.yaml`; list them in `frontend/assets/fonts/README.md`
- [x] 3.2 Load all four faces into the PDF theme (`italic:`, `boldItalic:`)
- [x] 3.3 Add the inline helper (parse with `md.Document().parseInline`; `strong`/`em` to bold/italic spans; `RichText` with `overflow: span`) and use it for paragraphs, bullet text, headings and table cell text. Verify the three new tests, `pdf-export: Embedded typeface`, `pdf-export: Long preparation spans pages` and all other PDF tests pass

## 3b. No blank pages (found at the owner check)

- [x] 3b.1 Write the PDF-layer test `pdf-export: No blank pages` (recipes ending at finely spread heights, alone and in a book; the helper treats a page without a content stream as empty) and verify it fails on the current code
- [x] 3b.2 Route every flowing section (recipe, chapter, book opening) through one helper that drops trailing spacers before building the `MultiPage`; verify the test and all PDF tests pass, and that no book of the real library has a blank page (temporary scan, removed afterwards)

## 4. Docs and verification

- [x] 4.1 Update the README architecture note: PDFs embed Lora in regular, bold, italic and bold italic
- [x] 4.2 Run `flutter analyze` and `flutter test --concurrency=1` in `frontend/` and verify both pass (no screen or flow changes, so the Windows integration run is not required)
- [x] 4.3 Owner exports "LAS SETAS COMO INGREDIENTE PRINCIPAL" and "LAS RECETAS DE MAMA" from the Windows app and checks the tables in "PARTES DE LAS SETAS", "SETAS AL NATURAL" and the step-by-step grids (PAELLAS, Croquetas, Canelones, Lasaña, Empanadillas), and that their bold titles ("Pasos para preparar…", "FORMAS DE SOMBRERO", "TABLA DE TIEMPOS") print in bold without asterisks

## Workflow follow-up

- Archive the change once the owner has checked the PDFs.
