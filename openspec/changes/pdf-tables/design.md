# Design

## Context

`PdfService._markdownToPdf` renders a subset of markdown line by line:
- headings, bullets and paragraphs (split at blank lines, `TextOverflow.span`);
- whole-line `image://` images.

Table lines (`| … |`) fall through as paragraph text. A row holding images matches the image regex, so only its first image is drawn and the rest of the row is lost.

The app stores tables as GFM pipe tables, with a header row, a `| --- |` delimiter and body rows. `TableData.fromMarkdown` (`frontend/lib/data/table_data.dart`) already parses them, padding rows to the header's column count and decoding `<br>` to newlines. The screen (`MarkdownView._table`) draws bordered grids, a shaded bold header row, top-aligned cells, and captioned images in cells.

What the current library contains (7 chapter presentations):
- **Text tables:** up to 11 columns of single words ("PARTES DE LAS SETAS").
- **Photo grids:** 2–3 columns, 4–5 rows, each cell exactly `![caption](image://hash)`.
- **Header rows:** every table has an all-empty one.
- **Cells:** no cell holds both text and an image, and none uses `<br>` today.

Inline formatting reaches the PDF as raw text. The editor (AppFlowy) stores bold as `**…**` and italic as `_…_`, and hand-written source may use `*…*` or `__…__`. The PDF theme has only Lora Regular and Bold. The screens parse markdown with the `markdown` package (already a direct dependency).

## Goals / Non-Goals

**Goals:**
- Every markdown table prints as a bordered grid in recipe and book PDFs, wherever `_markdownToPdf` is used: presentations, introductions, preparation and notes.
- Photo grids keep all their images, with captions, and honour "Incluir imágenes".
- Long tables don't break PDF generation.
- Bold, italic and bold italic print styled everywhere rich text prints, with no markers.
- PDFs cover every formatting the editor offers.

**Non-Goals:**
- Column alignment from `:---:` and merged cells (the editor offers neither).
- Other inline markdown the editor doesn't offer (links, inline code, strikethrough). Its text prints, and its markers may remain.
- Horizontal scrolling equivalents: wide tables are fitted to the page, never split sideways.
- Changing how the screen renders tables.

## Decisions

**Detect table blocks in `_markdownToPdf`.** A run of consecutive lines whose trimmed form starts with `|` is a table block when its second line is a delimiter row. The block is checked before the heading, bullet and image rules, and it flushes the paragraph buffer first. A block without a delimiter stays paragraph text, as GFM does. The block is parsed with `TableData.fromMarkdown`, which reuses the editor's parser, so `<br>` and padding behave identically.

**Render with `pw.Table`.**
- **Grid:** `TableBorder.all` with a thin grey line, and columns spanning the content width (sizing below).
- **Cells:** top-aligned, with 4 pt padding.
- **Page breaks:** `pw.Table` is a spanning widget in a `MultiPage`, so a long table breaks between rows. A single row can't split, but rows are bounded: images are capped in height (below), and the library has no long text cells.
- **Header row:** row 0 prints bold on a light grey background, unless all its cells are empty after trimming, in which case it is dropped. The screen still shows the empty strip; in print it is pure noise, and every current table has one.
- **Alternative considered:** a `Row` per table row. It can't break across pages and duplicates the layout code `pw.Table` already provides.

**Cell content.**
- **Parsing:** each image token `![caption](image://<sha256>)` is extracted, and the remaining text (newlines kept) becomes one `pw.Text`.
- **With images included:** each image is scaled to fit the column's inner width (content width ÷ columns, minus padding), capped at 200 pt high. Its caption goes below at 9 pt, then any text.
- **With images excluded:** only the caption text is shown, in the cell's normal style, so a step-by-step grid still reads as steps.
- **Missing image files:** skipped silently, as elsewhere.

**Type size and column widths measured from the words (refined during apply).** The plan had equal columns and a size chosen by column count (≤4: 11 pt, 5–7: 9, ≥8: 8). With equal 47 pt columns, real words such as "Ov.Acampanado" don't fit at 8 pt.
- **Measurement:** each column's longest word (cell text and captions, at least 3 em) is measured in Lora Bold, the widest face, using the font's own glyph advances (`TtfParser`, exported by the `pdf` package).
- **Type size:** the largest size, in 0.5 pt steps from the body size (12 pt, the theme default) down to 7 pt, at which all columns fit their longest word plus padding.
- **Column widths:** columns share the page width in proportion to the width they need.
- **Header on page breaks:** the header row repeats when a table breaks across pages.

**Fixed column widths** (`FixedColumnWidth`) mean each cell image can be sized to its column with the existing `_image` helper, with no extra empty space.

**Inline bold and italic via the `markdown` package.** A helper, `_inline(String text, {pw.TextStyle? base})`, parses the text with `md.Document().parseInline` and walks the nodes.
- **Mapping:** `strong` sets bold and `em` sets italic, and the two combine to bold italic. Text nodes become `pw.TextSpan`s, and the whole is a `pw.RichText` with `overflow: span`, so long paragraphs still cross pages.
- **Where it applies:** paragraphs, bullet text, headings (already bold, and italic stays possible) and table cell text.
- **Why this approach:** the screen parses with the same library, so `**`, `__`, `*`, `_` and nesting are interpreted exactly as on screen, with no hand-written regex. Unknown inline elements (links, code) contribute their text content.
- **Alternative considered:** a regex for `**`/`_`. It is fragile with underscores inside words and with nesting.

**Fonts.**
- **New files:** add `Lora-Italic.ttf` and `Lora-BoldItalic.ttf` from the same official static release (cyrealtype/Lora-Cyrillic v3.021, `fonts/ttf/`, unmodified because of the Reserved Font Name), next to the existing files.
- **Asset paths:** declared in `pubspec.yaml`, and `frontend/assets/fonts/README.md` lists all four files.
- **Theme:** `ThemeData.withFont(base:, bold:, italic:, boldItalic:)`.
- **Size:** subsetting keeps a PDF's size growth to the glyphs actually used.
- **Download:** downloading the two files is a step in the apply phase, done with the owner's go-ahead.

**No blank pages (found at the owner check).** The owner's check found blank pages, and a scan of the real library found 6 across the three books, for example after the "SETAS AL NATURAL" table and after "Paella bruta".
- **Cause:** every paragraph, table and section is followed by a spacer (`SizedBox`, 6–12 pt). When a section's content ends within that height of the bottom margin, `MultiPage` starts a new page for the trailing spacer alone. This was pre-existing; the new tables and paragraph splits only moved where content ends.
- **Fix:** all flowing sections (recipe, chapter, book opening) go through one helper, `_section`, which drops trailing spacers before building the `MultiPage`. Spacers between widgets stay; a page break there just starts the next page with a small gap.

**Tests (PDF layer, `pdf_service_test.dart`)**, using the existing `_Pdf` helper (page-ordered runs with positions, and images with boxes):
- `pdf-export: Text table`: header and cell words appear in table order. The two parts of a `<br>` cell are on different y positions at the same x, and the text contains no `|` or `---`.
- `pdf-export: Empty header row`: a paragraph, then a table with an empty header. The first body word sits less than two line heights below the paragraph's last line (an empty header row would add a full row).
- `pdf-export: Photo grid`: a book whose chapter introduction has a 3-column table of captioned images. The PDF has 3 images on the same page with equal y and increasing x, and all three captions are present.
- `pdf-export: Photo grid without images`: a recipe printed with images excluded has zero images, and all captions are present.
- `pdf-export: Long table spans pages`: an 80-row table builds with at least 2 pages, and each "Fila N" appears exactly once.
- `pdf-export: Wide table`: the library's 11-column table. Every word prints whole on one row, and its measured end lies before the next word's start and the right margin.
- `pdf-export: Bold and italic in a paragraph`: each phrase's runs use the font resource whose base font is Lora-Bold, Lora-Italic or Lora-BoldItalic respectively, all embedded, and the text has no `*` or `_`. The `_Run` helper gains the active font name from `Tf`.
- `pdf-export: Bold in list items and table cells`: the bold words in a bullet and in a cell are drawn with Lora-Bold, without markers.
- `pdf-export: Content using every editor format`: a chapter introduction with `##`, `###`, bold, italic, a list, a table and an image exports. Its text contains none of `##`, `**`, `|`, `---` or `![`, and it has one image.

- `pdf-export: No blank pages`: 217 recipes (7 paragraph counts × 31 ingredient counts) end at finely spread heights. No page of any of them, or of the book containing them, is blank, i.e. without text or images. The test helper treats a page without a content stream as empty.

The existing `pdf-export: Embedded typeface` keeps passing: every font is still a Lora face.

## Risks / Trade-offs

- [A table row taller than a page (huge text cell) still can't split] → Out of reach with `pw.Table`. No such table exists; images are height-capped. Noted, not handled.
- [Dropping an empty header differs from the screen] → Deliberate for print. Easy to revert if the owner prefers the strip.
- [Markdown parsing changes text the old code printed literally (e.g. a stray `*` or `_word_`)] → Intended: it matches how the screen already shows that text.
- [Two more font files, about 400 KB in the app bundle] → Acceptable for a desktop/Android app; the PDFs only carry the glyphs used.
- [Mojibake characters in table captions show as missing glyphs] → Repaired by the planned data-repair change.
