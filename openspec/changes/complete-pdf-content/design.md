# Design

## Context

`PdfService.buildBookPdf` queries top-level chapters directly (`parent_chapter_id IS NULL`, `ORDER BY position`), skips any chapter without recipes, and draws a fixed cover page with the presentation as plain `pw.Text`. `_buildRecipePage` ignores `recipe.image`; `_markdownToPdf` already renders headings, bullets, paragraphs and `image://` images and is reused below. The screen lists chapters and recipes through `LocalRepository.listChapters` / `listRecipes` (`position, rowid`) and shows sub-chapters before recipes. Owner choices (recorded in the proposal): photo floating right beside title and ingredients; full chapter pages; screen order; cover page, then the presentation.

Library figures that shape the layout: 145 of 561 recipes have a photo, none of them also has an introduction; the longest ingredient list beside a photo is 24 lines (40 overall); chapters nest at most 3 levels deep (top level plus two).

## Goals / Non-Goals

**Goals:**
- Recipe PDFs (single and in books) show the recipe photo as specified, honouring "Incluir imágenes".
- Book PDFs contain every chapter and sub-chapter with its cover, introduction and note, and every recipe, in screen order.
- Presentation and introductions render as formatted rich text.

**Non-Goals:**
- Table of contents, page numbers, running headers.
- Print options for book export (it always includes images and introductions, as today).
- Inline markdown (bold/italic) or tables in PDFs; `_markdownToPdf` keeps its current subset.
- Repairing garbled characters in the stored data: a separate change.

## Decisions

**Recipe top block as a two-column row.** With a photo and images included, the first part of the recipe is a `Row`: left `Expanded` column with the title and ingredients (servings, group titles, bullets); right column a fixed width (about 40% of the content width, roughly 200 pt) holding the photo, scaled to fit that width and capped in height (about 260 pt). The introduction (if included), preparation and notes follow below the row, so the preparation always starts below the photo's bottom edge. Without a photo, or with images excluded, the layout stays as today (title, introduction, ingredients, preparation, notes).
- *Introduction placement:* below the row, before the preparation. No current recipe has both a photo and an introduction; keeping the row to title and ingredients keeps it short. Assumption recorded; easy to move into the left column later.
- *Long ingredient lists:* a `Row` cannot split across pages in the `pdf` package. If the left column has more than 30 ingredient lines, only the title sits beside the photo and the ingredients flow below the row. The cap is chosen with margin against the page height; a test uses 40 lines.
- *Alternative: photo above or below the title, full width.* The owner preferred the floating layout.

**Walk the tree through the repository, in screen order.** `buildBookPdf` recurses over chapters with `listChapters(bookId, parentChapterId:)` and `listRecipes(chapterId)` / `getRecipe`, the same calls (and ordering) the screens use, replacing the raw `position`-only queries. For each chapter, at any depth: add its chapter section, recurse into its sub-chapters, then add its own recipes (each a `MultiPage`, so each starts on a new page). Chapters with neither recipes, sub-chapters nor introduction still get their title page, so the PDF mirrors the screen.

**Chapter section as a `MultiPage`.** Title (size by depth: 24 / 20 / 18 pt), cover image if any (centred, capped height), then `_markdownToPdf(presentation)` and the note under a "Notas" heading. As a `MultiPage` the introduction flows onto further pages when long. Chapters without content beyond the title keep the current centred title page.

**Book opening.** Page 1 (`pw.Page`): title and cover image, centred. If the presentation or note is non-empty, a `MultiPage` follows with `_markdownToPdf(presentation)` and the note. No presentation text is drawn as raw markdown any more.

**Images in book PDFs.** Recipe photos, chapter covers and images inside presentations/introductions are all included (book export has no image option). Missing image files are skipped silently, as `_markdownToPdf` does today.

**Long text spans pages (found during apply).** A smoke export of the real library failed on "Lasaña Boloñesa": `_markdownToPdf` buffered every plain line (blank lines included) into one `pw.Text`, and a `pw.Text` only breaks across pages with `overflow: TextOverflow.span` (the default is `visible`). Its 2,931-character preparation, taller with Lora's line height, exceeded a page and the whole export threw "Widget won't fit into the page". Fix: a blank line ends a paragraph (one `pw.Text` per paragraph, as markdown intends), and paragraphs use `TextOverflow.span`, so even a single paragraph longer than a page continues on the next.

**Tests (PDF layer, `pdf_service_test.dart`).** The `_Pdf` helper gains positions: text runs with their `Td`/`Tm` coordinates and image placements from `q w 0 0 h x y cm /Ix Do Q`, per page in document order. Each new scenario gets a test named after it:
- `pdf-export: Recipe photo beside the ingredients`: image x is in the right half of the page, the title and ingredient text runs are left of the image, and the first preparation run's y is below the image's bottom y. A 40-ingredient recipe with a photo is also built without error.
- `pdf-export: Chapter without recipes`: decoded text contains the chapter title and introduction, then the sub-chapter and its recipe, in that order.
- `pdf-export: Sub-chapters in screen order`: decoded text order (page by page) is chapter → sub-chapter A → A's nested sub-chapter → its recipe → A's own recipe → sub-chapter B → B's recipe → the chapter's own recipe (created first, printed last).
- `pdf-export: Chapter page content`: title, cover image (one image), introduction heading and bullet text present, no "##", note text present.
- `pdf-export: Book cover and presentation`: page 1 has the title and one image; the presentation text is on page 2 with no "##".
- `pdf-export: Long preparation spans pages`: a recipe with a many-paragraph preparation and one with a single paragraph longer than a page each build with at least 2 pages and their first and last words in order; a book containing them exports.
The existing `Recipes start on new pages` (page count 5 for a book without presentation) and `Skip images` (now also covers the photo) keep passing.

## Risks / Trade-offs

- [The row can't split across pages] → 30-line cap with ingredients flowing below; covered by the 40-line test.
- [Position parsing in tests is brittle against `pdf` package updates] → Assertions use coarse geometry (halves of the page, above/below), not exact coordinates.
- [Much longer book PDFs (more pages, more images): slower export] → Accepted; the owner checks the full "LAS SETAS COMO INGREDIENTE PRINCIPAL" export by eye and timing.
- [Garbled characters in stored text now show as missing-glyph boxes in more places (introductions)] → Fixed by the planned data-repair change.
