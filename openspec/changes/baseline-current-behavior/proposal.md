## Why

The project moved from spec-kit (one spec per feature, `specs/001`–`005`) to OpenSpec, which keeps one living spec per capability. There are no OpenSpec specs yet, so future changes have nothing to diff against. This change records how the app behaves today (v1.4.0) as the baseline. It describes existing behavior only; no code changes.

## What Changes

- Add baseline specs for every user-facing capability, derived from `specs/002`–`005` and checked against the code at v1.4.0. Where the code and the old specs disagree, the specs describe the code.
- Freeze `specs/` as historical record (spec-kit), no longer updated.
- Known gaps where the shipped app falls short of the old spec-kit specs are listed in `design.md` as candidates for future changes, not as requirements.

## Capabilities

### New Capabilities

- `library-structure`: books, nested chapters and recipes — creating, editing, deleting, ordering.
- `library-browsing`: list presentation of books, chapters and recipes, and the read-only recipe view.
- `content-editing`: markdown rich content, the WYSIWYG/source editor, the recipe edit mode and ingredients editor.
- `legacy-import`: importing a legacy JSON recipe book (schema v2).
- `recipe-search`: full-text search across all recipes.
- `pdf-export`: printing a single recipe and exporting a whole book to PDF.
- `library-backup`: exporting and restoring the whole library as one `.recetarios` file.
- `favorites`: favorite chapters and recipes, the Favorites screen and its ordering.
- `app-platform`: local-only, Spanish UI, supported platforms, data location, schema upgrades and settings.

### Modified Capabilities

None (no specs existed before).

## Impact

Documentation only: adds `openspec/specs/*`. No code, data or build changes.
