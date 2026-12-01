# Proposal

## Why

Tables in rich text (book and chapter presentations, recipe introductions, preparation and notes) print as raw markdown in PDFs, for example `| --- | --- |`. The app shows them as real tables. `_markdownToPdf` has no table support, and for a table row that holds images it keeps only the row's first image. The owner found this while checking the book PDFs. Seven chapter introductions in the current library have tables:
- "PARTES DE LAS SETAS" has several text tables of up to 11 columns.
- "SETAS AL NATURAL" has a 3-column table.
- Five chapters have step-by-step photo grids with captions: PAELLAS, Croquetas, Canelones, Lasaña and Empanadillas.

Bold and italic print as raw markers too. The editor toolbar offers Bold and Italic, but PDFs show `**Pasos para preparar una paella**` literally. The library has 12 bold passages, most of them titles directly above these tables, so once the tables print properly the asterisks would be the most visible leftover markdown.

## What Changes

- **Tables print as tables:** a grid with thin borders, one PDF table per markdown table. Cells are top-aligned, as on screen.
- **Header row:** printed in bold on a light shaded background. If every header cell is empty, the header row is left out. All the tables in the current library have an empty header row (an artefact of the old import), and an empty shaded strip would only add noise.
- **Cell content:**
  - Text, with line breaks kept (`<br>`, which the table editor writes).
  - Images, each scaled to fit its column, with its caption below.
- **Without images:** when "Incluir imágenes" is unticked, image cells show only their captions, so a step-by-step grid still reads as a list of steps.
- **Long tables:** they continue onto the next page, breaking between rows.
- **Wide tables:** columns share the page width, and tables with many columns use a smaller type size so words fit (11 columns at about 47 pt each).
- **Bold and italic:** print as Lora Bold, Lora Italic and Lora Bold Italic wherever rich text prints: paragraphs, list items, headings and table cells. The markers (`**`, `*`, `__`, `_`) never print.
- **New font files:** Lora Italic and Lora Bold Italic, from the same official, unmodified static Lora release (SIL OFL 1.1) as the regular and bold files already bundled.
- **No blank pages (found at the owner check):** a section whose content ended right at the bottom margin used to get an extra blank page (6 in the current library, e.g. after the "SETAS AL NATURAL" table and after "Paella bruta").
- **Rule for PDF formatting:** PDFs render every formatting the editor offers (bold, italic, section title, subtitle, bulleted list, table, image), so no editor formatting prints as raw markdown.

## Capabilities

### New Capabilities

### Modified Capabilities
- `pdf-export`: new requirement "Tables in PDFs" (grid, header row, cell text and images, page breaks between rows, honoring "Incluir imágenes"); new requirement "Bold and italic text"; new requirement "No blank pages"; new requirement "Editor formatting in PDFs" (everything the editor offers prints formatted, never as markdown).

## Impact

- Code: `frontend/lib/data/local/pdf_service.dart`. `_markdownToPdf` recognises table blocks (header, delimiter and body rows). A new table builder uses `pw.Table`, with cell parsing reusing `TableData.fromMarkdown` (`frontend/lib/data/table_data.dart`).
- Tests: `frontend/test/data/pdf_service_test.dart`, with one test per new scenario.
- Inline formatting is parsed with the `markdown` package the screens already use, mapped to text spans.
- Assets: `frontend/assets/fonts/Lora-Italic.ttf` and `Lora-BoldItalic.ttf` (about 200 KB each), `frontend/pubspec.yaml`, `frontend/assets/fonts/README.md`. The README architecture note gains the italic styles.
- No data, schema, dependency or screen changes.
