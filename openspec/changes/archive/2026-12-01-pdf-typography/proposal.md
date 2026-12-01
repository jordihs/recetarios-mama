# Proposal

## Why

PDFs use the PDF standard Helvetica font, which looks plain and covers only Latin-1. Because the bullet character "•" (U+2022) is outside Latin-1, every ingredient line and every bulleted list prints a crossed box (the missing-glyph placeholder) instead of a bullet, in both single-recipe and whole-book PDFs; curly quotes, ellipses and long dashes would do the same. No spec scenario covered lists or typography, so no test caught it.

## What Changes

- All PDF text uses the Lora serif typeface (regular and bold), embedded in each PDF and bundled with the app. The owner chose it from a sample sheet of eight typefaces.
- Ingredient lines and markdown list items (`- ` / `* `) show the font's own bullet, and long items wrap aligned with their text.
- `pdf-export` gains two requirements (visible bullets; embedded book typeface) with three scenarios, each with an automated PDF-layer test.
- No runtime download, no new package dependency, no setting. Screen rendering and the editor are unchanged.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `pdf-export`: adds "Lists render with visible bullets" and "Embedded book typeface" (all text in one embedded serif typeface that can show typographic characters beyond Latin-1).

## Impact

- Assets: `frontend/assets/fonts/` (two TTF files, about 420 KB in total, plus the OFL licence and a README); `frontend/pubspec.yaml` declares them.
- Code: `frontend/lib/data/local/pdf_service.dart` (font loading, document theme, bullet rows); `frontend/lib/app/providers.dart` only if the service's construction changes.
- Tests: `frontend/test/data/pdf_service_test.dart` (text helper decodes embedded-font text; three new tests).
- Docs: README.md Architecture section.
- The app grows by about 420 KB; each PDF embeds only the characters it uses. Existing PDFs are not regenerated.
