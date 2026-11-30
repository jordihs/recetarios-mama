## Context

Until v1.4.0 the project used spec-kit: `specs/001`–`005`, one folder per feature, each frozen at the time it was written, several of them later overridden by code (see their "Post-implementation changes" notes). This change switches to OpenSpec's living, per-capability specs. It writes no code.

## Goals / Non-Goals

**Goals:** one baseline spec per capability describing what v1.4.0 actually does, so future changes can be expressed as deltas; record where the app falls short of earlier intentions.

**Non-Goals:** converting the spec-kit features into OpenSpec changes (history stays in `specs/`); fixing any gap listed below.

## Decisions

- **Code wins over old specs.** Every requirement was checked against the code at commit `d5924a7`. Where spec-kit specs promised more than shipped, the baseline describes what shipped and the difference is listed under Known gaps.
- **Capabilities by user-visible area**, flat kebab-case names (`library-structure`, `favorites`, …), not by feature number.
- **`specs/` is frozen**, marked historical by its own README; `.specify/` and the spec-kit skills are removed so only one workflow is offered.

## Known gaps (candidates for future changes)

1. **Search ignores ingredients.** Only title, introduction, preparation and note are indexed (spec 002 FR-036 included ingredients).
2. **Book PDF is reduced.** No index/table of contents; chapter introductions are not printed (only a title page); the cover prints the presentation as raw markdown text; subchapters and their recipes are omitted (only top-level chapters' own recipes are included). Spec 002 FR-029 and spec 003 required more.
3. **Card descriptions are always empty.** The data layer never derives a description from the presentation/introduction, so list cards show title and image only (spec 002 FR-006, spec 003 FR-013).
4. **Unsaved-changes warning only for recipes.** Book and chapter forms discard edits on back without asking (spec 002 edge case).
5. **Legacy v1-shaped files are not rejected** (spec 003 FR-007); they import with empty introductions.
6. **Fallback cover images ignore subchapters** (spec 003 FR-016/017 asked for the whole subtree).
7. **Legacy import on Android cannot read sibling images** through content URIs; they are reported as missing.
8. **Favorites manual walkthrough** (spec 005 T028/T032) was never recorded.
9. **Release APK is signed with the debug key.**

## Risks / Trade-offs

- [Baseline mis-describes a behavior] → each spec is reviewed by the owner before archiving; later changes correct it via MODIFIED deltas.
