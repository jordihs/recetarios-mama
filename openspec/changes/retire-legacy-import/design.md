## Context

Legacy import (`openspec/specs/legacy-import`) converts the original JSON recipe books into library content. The family collection was imported long ago; its result is in the live library and in `database/biblioteca.recetarios`. The importer is now dead weight.

## Goals / Non-Goals

**Goals:** remove the importer and everything that exists only for it; retire the `legacy-import` capability.

**Non-Goals:** changing library backup/restore. `ArchiveService` keeps accepting old archive quirks (missing ids, `children` key, Python-repr ingredients, `"None"` images) because old `.recetarios` files may still be restored.

## Decisions

- **Delete rather than hide.** No feature flag: the format will not come back, and git history preserves both the code and the `legacy/` data.
- **Remove `setChapterCover`/`setBookCover`** from the repository, since only the importer's fallback-image pass uses them. Users set covers through the book/chapter forms.
- **Drop now-unused strings** (`importLegacy*`, `importReport*`, `keepBoth`, `replaceExisting`) and reword `noBooks`.
- **Known gaps 5–7** of the baseline (`openspec/changes/archive/2026-11-30-baseline-current-behavior/design.md`) disappear with the feature; no follow-up needed.

## Risks / Trade-offs

- [Someone needs to re-import an original JSON book] → restore from git history (`legacy/` and the importer at the commit before this change).
