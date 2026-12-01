# Design

## Context

`PdfService` builds PDFs with the `pdf` package (3.13.0) and no theme, so all text uses the standard Type 1 Helvetica font, which supports only code points 0x00–0xFF. For any other character (no `fontFallback` set), the package draws a crossed-box placeholder and, with asserts on, prints `Unable to find a font to draw "…"`. "•" is put into text in two places: the ingredient loop in `_buildRecipePage` and the `- ` / `* ` branch of `_markdownToPdf`; both feed single-recipe and book PDFs. The owner compared eight typefaces on a sample sheet built from a real recipe and chose Lora.

## Goals / Non-Goals

**Goals:**
- Every PDF (recipe, book cover, chapter pages, recipe pages) uses embedded Lora Regular/Bold.
- Bullets render, with a hanging indent for wrapped items.
- Tests that fail on today's output and guard the font, the characters and the bullets.

**Non-Goals:**
- Emoji or scripts Lora lacks; they would still show the placeholder.
- Italic text, numbered or nested lists, inline markdown in PDFs (not rendered today either).
- Book-PDF content gaps (skipped recipe-less chapters, chapter introductions, sub-chapters): a later change.

## Decisions

**Bundle the official static Lora Regular and Bold, unmodified.** The `pdf` package cannot select a weight from a variable font, and Google Fonts ships Lora only as one (`Lora[wght].ttf`). The Lora project (`github.com/cyrealtype/Lora-Cyrillic`, `fonts/ttf/`, v3.021) publishes static builds, which are used as they are: "Lora" is a Reserved Font Name under the OFL, so a modified copy (such as one cut from the variable font) could not be shipped under that name. They live in `frontend/assets/fonts/` (about 200 KB and 220 KB) with `OFL.txt` (the SIL Open Font License, which permits bundling and is shipped with them as an asset) and a README recording the source. Coverage was checked: all of Basic Latin and Latin-1 except the invisible soft hyphen (U+00AD, absent from the library), plus • “ ” ‘ ’ … – — €.
- *Alternative: cut static instances from the variable font with fontTools.* About 150 KB smaller in total, but the result is a modified version that must be renamed under the OFL.
- *Alternative: download fonts at runtime (`PdfGoogleFonts` from the `printing` package).* Rejected: the app is offline-only and that adds a dependency.
- *Alternative: draw bullets as circles (`pw.Bullet`) and keep Helvetica.* The original plan; superseded because Helvetica itself is the problem.
- *Alternative: other typefaces (Source Serif 4, EB Garamond, Literata, Open Sans, Lato, Noto Sans).* Shown on the sample sheet; owner preference.

**Load fonts through an injectable loader and apply them as the document theme.** `PdfService` takes an optional font loader (`Future<ByteData> Function(String assetPath)`), defaulting to `rootBundle.load`; tests pass a loader that reads the same files from disk, so PDF tests stay plain unit tests. The two fonts are loaded once per service and passed as `pw.ThemeData.withFont(base:, bold:)` to `pw.Document(theme:)` in both `buildRecipePdf` and `buildBookPdf`, which covers every page and text style without touching each `pw.Text`. The `pdf` package subsets embedded fonts to the characters used, keeping PDFs small.

**Bullets as a row with the font's own "•".** Each item becomes a `Row` of a fixed-width "•" and an `Expanded` text, so wrapped lines align with the item text and the bullet matches the typeface.

**Test helper decodes embedded-font text.** With TrueType fonts the package writes text as Identity-H glyph codes, not readable strings, so `_Pdf.text` in `pdf_service_test.dart` is rewritten to map codes back to characters through each font's `ToUnicode` CMap (keeping literal-string decoding for any standard-font text). Existing PDF tests keep their assertions and validate the helper. New tests:
- `pdf-export: Embedded typeface`: recipe and book PDFs reference only `Lora` fonts with embedded font files (`/FontFile2`), and no standard font such as Helvetica.
- `pdf-export: Typographic characters`: the decoded text contains “ ” ‘ ’ … — and no "Unable to find a font" warning is printed (captured with a `print` zone).
- `pdf-export: Bulleted lists`: every ingredient and list item appears after a "•" in the decoded text and no warning is printed.

## Risks / Trade-offs

- [The test helper decodes text wrongly] → It is validated by the existing tests on known text (accents, titles) before new tests rely on it.
- [Fonts fail to load at runtime (missing asset declaration)] → `Embedded typeface` runs against the real asset files, and the owner's manual print check exercises `rootBundle` in the built app.
- [Slightly different page breaks and spacing versus Helvetica] → Accepted; checked by eye on one recipe and one book.
