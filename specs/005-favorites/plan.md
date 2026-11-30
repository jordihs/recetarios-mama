# Implementation Plan: Favorites Section

**Branch**: `005-favorites` | **Date**: 2026-08-12 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/005-favorites/spec.md`

**Note**: This template is filled in by the `/speckit-plan` command. See `.specify/templates/plan-template.md` for the execution workflow.

## Summary

Add a quick-access shortcut layer over the existing book/chapter/recipe hierarchy: any chapter or recipe can be starred via a heart toggle, and a permanent "Favorites" entry on the main page opens a two-tab screen (Recipes, Chapters — Recipes selected by default, titles-only) listing them independently reorderable. Favorites are pure references (two new join tables, `favorite_recipes` and `favorite_chapters`, each `ON DELETE CASCADE` to their target) — nothing about the underlying chapter/recipe changes. Because every screen in the app already navigates via `context.push()` on the real hierarchical route (e.g. `/books/:bookId/chapters/:chapterId/recipes/:recipeId`), opening an item *from* Favorites the same way gets correct back-navigation (FR-012/013) for free from go_router's existing imperative push stack — no custom navigation override is needed. The remaining new work is the two favorites tables + repository, the heart-toggle widget wired into existing item cards/detail screens, the two-tab Favorites screen (with drag-and-drop reordering — see Post-implementation note below), the half-height Favorites entry card on the main page, and making sure the Favorites screen's scroll position survives a push/pop round trip (FR-014).

## Technical Context

**Language/Version**: Dart 3.x / Flutter (existing frontend, `sdk: ^3.12.1`) — unchanged

**Primary Dependencies**: No new packages. Uses existing `sqflite`/`sqflite_common_ffi` (local DB), `flutter_riverpod` (state), `go_router` (navigation) — all already in `pubspec.yaml`

**Storage**: Same local SQLite database (`recetarios.db`, opened via `AppDatabase`). Schema bumps from `user_version = 2` to `3`, adding two small join tables (`favorite_recipes`, `favorite_chapters`) with `ON DELETE CASCADE` foreign keys into `recipes`/`chapters`. No changes to existing tables

**Testing**: Existing harnesses — `flutter test` unit tests against `TestDatabaseFixture` (in-memory ffi DB) for the new repository methods (mirroring `test/data/local_repository_test.dart`), plus widget tests for the heart toggle and the Favorites screen where existing widget-test coverage exists

**Target Platform**: Windows, Linux, Android (current supported platforms) — no platform-specific work; the feature is pure Dart/Flutter over the existing local data layer

**Project Type**: Single Flutter project (`frontend/`) — no backend, unchanged since the v1.3.0 Dart local-data-layer migration (feature 004)

**Performance Goals**: Consistent with existing list/detail screens — favorites lists are expected to be small (tens of items, not thousands); no pagination needed. Toggling a favorite and reflecting it in the UI: <100 ms, matching existing reorder/edit interactions

**Constraints**: Offline, single-user, single-device (per existing project memory — no sync). Spanish UI strings (new strings added to `frontend/l10n/app_es.arb`); English code/docs, matching the constitution's Language Standards principle

**Scale/Scope**: Touches the local data layer (schema + repository), the Riverpod provider graph, the router, the main page, chapter/recipe list and detail screens (heart toggle), and one new screen (Favorites, two tabs)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| # | Principle | Assessment | Status |
|---|-----------|------------|--------|
| I | Code Quality First | New `favorite_recipes`/`favorite_chapters` tables and a `FavoritesRepository` follow the exact shape of the existing `LocalRepository`/`*Repository` split; no new architectural pattern introduced | PASS |
| II | Testing Excellence | New repository methods get unit tests against `TestDatabaseFixture`, mirroring existing coverage for CRUD/reorder/cascade-delete | PASS |
| III | UX Consistency | Originally planned to reuse the move-up/move-down control; implementation switched to drag-and-drop (see note below). Reuses the existing compact/titles-only toggle, and existing `ItemCard`/list-screen conventions; no new interaction pattern | PASS |
| IV | Performance & Efficiency | Favorites lists are small joins over indexed primary keys; no new perf risk | PASS |
| V | Simplicity (YAGNI) | No new dependency; back-navigation reuses go_router's existing push semantics instead of building a custom navigation-history override (see research.md R1) | PASS |
| VI | Language Standards | New user-facing strings added in Spanish to `app_es.arb`; plan/spec/code comments in English | PASS |

**Post-Phase-1 re-check**: Design artifacts introduce no new dependencies or architectural deviations; still PASS.

## Project Structure

### Documentation (this feature)

```text
specs/005-favorites/
├── plan.md              # This file
├── research.md          # Phase 0 output
├── data-model.md         # Phase 1 output
├── quickstart.md        # Phase 1 output
├── contracts/
│   └── favorites-repository.md   # Phase 1 output (new local data-layer contract)
└── tasks.md              # Phase 2 output (/speckit-tasks)
```

### Source Code (repository root)

```text
frontend/lib/
├── data/
│   ├── local/
│   │   ├── app_database.dart          # CHANGED: schema v3 — favorite_recipes, favorite_chapters tables
│   │   └── local_repository.dart      # CHANGED: favorites CRUD/reorder methods
│   ├── favorites_repository.dart      # NEW: thin wrapper over LocalRepository (mirrors books/chapters/recipes repos)
│   └── models.dart                    # CHANGED: FavoriteRecipeItem / FavoriteChapterItem DTOs (id/title/image/description + navigation target ids)
├── app/
│   ├── providers.dart                 # CHANGED: favoritesRepositoryProvider, favorite-id-set providers
│   └── router.dart                    # CHANGED: add /favorites route
├── features/
│   ├── favorites/
│   │   └── favorites_screen.dart      # NEW: two-tab screen (Recipes default/compact, Chapters), reorder controls, scroll-position restore
│   ├── books/
│   │   └── book_list_screen.dart      # CHANGED: renders the half-height Favorites entry above/alongside the book grid
│   ├── chapters/
│   │   └── chapter_list_screen.dart   # CHANGED: heart toggle on chapter item cards + chapter detail app bar
│   └── recipes/
│       ├── recipe_list_section.dart   # CHANGED: heart toggle on recipe item cards
│       └── recipe_view_screen.dart    # CHANGED: heart toggle in recipe detail app bar
├── widgets/
│   ├── favorite_toggle.dart           # NEW: reusable heart IconButton bound to favorite state
│   └── item_card.dart                 # CHANGED (maybe): accept an optional trailing favorite toggle slot
└── l10n/app_es.arb                    # CHANGED: new strings (favorites, recipes/chapters tabs, empty states)
```

**Structure Decision**: Same single-project (`frontend/`) layout established since feature 004; this feature adds one new local-data-layer concern (favorites tables + repository), one new screen, and small touch-points on existing list/detail screens for the heart toggle — no new modules or dependencies.

## Post-implementation note (recorded 2026-11-30)

Shipped in v1.4.0 (commit `ca230fc`) with these deviations from this plan:

- Reordering is drag-and-drop (`ReorderableListView` + new `frontend/lib/widgets/reorder_handle.dart`, which also exports the `reorderedIds` helper) in both Favorites tabs **and** in the recipe list inside a chapter (`recipe_list_section.dart`). Book and chapter grids keep move-up/move-down.
- `item_card.dart` gained a `horizontal` mode (fixed-height row) because grid cells cannot be drag-reordered; the Chapters tab and the detailed chapter recipe list use it instead of `ResponsiveCardGrid`.
- New asset `frontend/assets/icon/app_icon.png` (copy of `icon/icon_256.png`) declared in `pubspec.yaml` for the Favorites card.
- Full test suite must be run with `flutter test --concurrency=1` locally; parallel test isolates contend on the sqflite FFI global factory and intermittently hang.

## Complexity Tracking

*No constitution violations requiring justification.*
