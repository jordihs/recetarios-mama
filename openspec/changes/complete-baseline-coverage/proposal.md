## Why

The baseline specs were written by checking each spec statement against the code. The reverse check, going through what the code does and asking whether a spec covers it, found user-visible behaviors with no requirement. Without them a future change could remove or alter these behaviors without any spec noticing.

## What Changes

- Add requirements for existing behavior that the baseline missed. No code changes.
- Record two more known gaps found during the check (no busy indicator while generating PDFs; unused leftover UI strings).

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `content-editing`: table editing dialog, source-only fallback for content the formatted editor cannot represent, recipe form fields, how content renders (tables, headings), accepted image formats.
- `library-backup`: restoring archives written by older versions of the app.
- `app-platform`: startup screen, startup failure, and retry when the book list fails to load.

## Impact

Specs only (`openspec/specs/content-editing`, `library-backup`, `app-platform`). No code.
