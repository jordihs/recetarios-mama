---
description: "Task list for feature 005-favorites"
---

# Tasks: Favorites Section

**Input**: Design documents from `/specs/005-favorites/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/favorites-repository.md, quickstart.md

**Tests**: Included — the project constitution ("Testing Excellence") treats test coverage as non-negotiable, and the existing codebase always adds unit tests alongside new `LocalRepository` methods (`test/data/local_repository_test.dart`) and widget tests for new UI.

**Organization**: Tasks are grouped by user story (spec.md) to enable independent implementation and testing.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no unmet dependencies)
- **[Story]**: Maps the task to US1–US4 from spec.md
- All paths are under `frontend/` (single Flutter project — see plan.md)

---

## Phase 1: Setup

- [X] T001 Add new Spanish strings for this feature (Favorites card label, "Recipes"/"Chapters" tab labels, favorite/unfavorite tooltips, empty-state text) to `frontend/l10n/app_es.arb`

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Schema + data layer shared by every user story. No UI work can start until this phase is done.

- [X] T002 Bump `AppDatabase._version` to `3` and add `favorite_recipes` / `favorite_chapters` table definitions (per data-model.md) to `_createSchema` in `frontend/lib/data/local/app_database.dart`
- [X] T003 Add an `if (oldVersion < 3)` branch to `_upgradeSchema` in `frontend/lib/data/local/app_database.dart` that creates `favorite_recipes` and `favorite_chapters` for databases upgrading from v2
- [X] T004 [P] Add `FavoriteRecipeItem` and `FavoriteChapterItem` DTOs to `frontend/lib/data/models.dart` (per data-model.md)
- [X] T005 Implement favorites methods on `LocalRepository` in `frontend/lib/data/local/local_repository.dart`: `listFavoriteRecipes`, `listFavoriteChapters`, `favoriteRecipeIds`, `favoriteChapterIds`, `addFavoriteRecipe`, `removeFavoriteRecipe`, `addFavoriteChapter`, `removeFavoriteChapter`, `reorderFavoriteRecipes`, `reorderFavoriteChapters` (insert-at-top per research.md R4; depends on T002, T004)
- [X] T006 [P] Create `FavoritesRepository` wrapper in `frontend/lib/data/favorites_repository.dart` (thin delegation to `LocalRepository`, per contracts/favorites-repository.md; depends on T005)
- [X] T007 Add Riverpod providers `favoritesRepositoryProvider`, `favoriteRecipesProvider`, `favoriteChaptersProvider`, `favoriteRecipeIdsProvider`, `favoriteChapterIdsProvider` to `frontend/lib/app/providers.dart` (depends on T006)
- [X] T008 [P] Unit tests for the new `LocalRepository` favorites methods in `frontend/test/data/local_repository_test.dart`: add/remove, idempotent re-add, insert-at-top ordering, reorder persistence, cascade-delete when the underlying chapter/recipe is deleted (depends on T005)

**Checkpoint**: Favorites can be persisted, queried, and reordered at the data layer. UI work for any story can now begin.

---

## Phase 3: User Story 1 - Mark and Unmark Favorites (Priority: P1)

**Goal**: A heart toggle on every chapter and recipe (never on books), consistent everywhere that item appears.

**Independent Test**: Toggle the heart on a chapter and a recipe from their list card and from their detail view; confirm the icon state is consistent in both places and survives navigating away and back; confirm no heart appears on a book.

- [X] T009 [P] [US1] Create a reusable `FavoriteToggle` widget (heart `IconButton`, filled/outline per current state, calls `favoritesRepositoryProvider` add/remove and invalidates the id-set + list providers) in `frontend/lib/widgets/favorite_toggle.dart` (depends on T007)
- [X] T010 [US1] Add `FavoriteToggle` to chapter item cards in the chapter grid in `frontend/lib/features/chapters/chapter_list_screen.dart` (depends on T009)
- [X] T011 [US1] Add `FavoriteToggle` to the chapter's own detail app bar (only when `chapterId != null`, never for the book-level view) in `frontend/lib/features/chapters/chapter_list_screen.dart` (depends on T010 — same file)
- [X] T012 [P] [US1] Add `FavoriteToggle` to recipe item cards, both the compact titles-only rows and the normal grid, in `frontend/lib/features/recipes/recipe_list_section.dart` (depends on T009)
- [X] T013 [P] [US1] Add `FavoriteToggle` to the recipe detail app bar in `frontend/lib/features/recipes/recipe_view_screen.dart` (depends on T009)
- [X] T014 [P] [US1] Audit `frontend/lib/features/books/book_list_screen.dart` and the book form to confirm no favorite toggle is offered for books (FR-002) — no functional change expected
- [X] T015 [P] [US1] Widget test(s) for `FavoriteToggle` (tap toggles icon + underlying state; two toggles watching the same id stay in sync) in `frontend/test/widgets/favorite_toggle_test.dart` (depends on T009)

**Checkpoint**: Favoriting/unfavoriting works everywhere and is consistent, independent of the Favorites screen existing.

---

## Phase 4: User Story 2 - Browse Favorites From the Main Page (Priority: P1)

**Goal**: A permanent half-height Favorites entry on the main page opens a two-tab (Recipes default/compact, Chapters) screen listing current favorites.

**Independent Test**: With at least one favorite recipe and chapter, open the main page, confirm the Favorites card, tap it, confirm the Recipes tab is selected by default in compact view, switch to Chapters, confirm both show the right items; with zero favorites, confirm both tabs show an empty state.

- [X] T016 [P] [US2] Add the `/favorites` route (no path parameters) to `frontend/lib/app/router.dart`
- [X] T017 [P] [US2] Create the half-height Favorites entry card (app logo image, "Favorites" label) as its own widget, placed above — not inside — the existing `ResponsiveCardGrid` per research.md R5, in `frontend/lib/features/books/favorites_card.dart`
- [X] T018 [US2] Render the Favorites entry above the book grid in `frontend/lib/features/books/book_list_screen.dart` (depends on T016, T017)
- [X] T019 [US2] Create the `FavoritesScreen` scaffold with "Recipes"/"Chapters" tabs (Recipes selected by default) in `frontend/lib/features/favorites/favorites_screen.dart` (depends on T016)
- [X] T020 [US2] Implement the Recipes tab: compact titles-only list by default (reusing `ItemCard(compact: true)`), empty state, in `frontend/lib/features/favorites/favorites_screen.dart` (depends on T019 — same file)
- [X] T021 [US2] Implement the Chapters tab: normal (non-compact) card grid, empty state, in `frontend/lib/features/favorites/favorites_screen.dart` (depends on T020 — same file)
- [X] T022 [US2] Wire item taps in both tabs to `context.push` the item's real hierarchical route, resolved from `FavoriteRecipeItem`/`FavoriteChapterItem`'s `bookId`/`chapterId` (per research.md R1 and contracts/favorites-repository.md), in `frontend/lib/features/favorites/favorites_screen.dart` (depends on T021 — same file)
- [X] T023 [P] [US2] Widget tests for `FavoritesScreen` (Favorites card renders on the main page and opens the screen; Recipes tab selected by default in compact view; tab switch shows chapters; empty states per tab) in `frontend/test/widgets/favorites_screen_test.dart` (depends on T022)

**Checkpoint**: Favorites are fully browsable from the main page. Combined with Phase 3, this is the feature's MVP.

---

## Phase 5: User Story 3 - Reorder Favorites (Priority: P2)

**Goal**: Manual reordering within each tab, independent of the item's real position in its book/chapter.

**Independent Test**: With 3+ favorite recipes, drag-and-drop to reorder, leave and return to Favorites, confirm the order persisted; repeat for chapters; confirm a newly favorited item lands at the top.

- [X] T024 [US3] ~~Add a move-up/move-down reorder menu~~ (superseded in ca230fc by drag-and-drop via `ReorderHandle` + `ReorderableListView`) to the Recipes tab rows, calling `favoritesRepositoryProvider.reorderRecipes`, in `frontend/lib/features/favorites/favorites_screen.dart` (depends on T020)
- [X] T025 [US3] ~~Add the same move-up/move-down reorder menu~~ (superseded by drag-and-drop) to the Chapters tab cards, calling `favoritesRepositoryProvider.reorderChapters`, in `frontend/lib/features/favorites/favorites_screen.dart` (depends on T024 — same file)
- [X] T026 [P] [US3] Unit tests confirming reordered positions persist across a simulated app restart (fresh `LocalRepository` instance over the same test database) in `frontend/test/data/local_repository_test.dart` (depends on T005)

**Checkpoint**: Favorites can be manually ordered per tab, independently of each other and of the item's real location.

---

## Phase 6: User Story 4 - Favorites-Aware Back Navigation (Priority: P2)

**Goal**: Backing out of an item opened from Favorites returns to Favorites with that item back in view, without extra scrolling.

**Independent Test**: Open a favorited recipe nested several levels deep; back once returns to Favorites. With enough favorites to require scrolling, open one near the bottom and back returns to it already in view.

- [X] T027 [US4] Give each tab's list a stable, screen-owned `ScrollController` and ensure a data refresh (e.g. after toggling elsewhere) updates list contents without discarding/rebuilding the scrollable widget, in `frontend/lib/features/favorites/favorites_screen.dart` (depends on T022; see research.md R2) — verified no extra code was needed: Flutter's Navigator already keeps a covered route's widget/scroll state alive by default (confirmed empirically by T029)
- [ ] T028 [US4] (open — no recorded result; carried over to OpenSpec backlog) Manual verification of quickstart.md steps 6–7 (deep chapter drill-down back-navigation; scroll position restored on a long favorites list) — record outcome in quickstart.md's Validated section
- [X] T029 [P] [US4] Widget test asserting the `FavoritesScreen`'s `State`/scroll offset survives a simulated push-then-pop (i.e. it is not disposed/reset when covered and revealed) in `frontend/test/widgets/favorites_screen_test.dart` (depends on T027)

**Checkpoint**: All four user stories are complete and independently verified.

---

## Phase 7: Polish & Cross-Cutting Concerns

- [X] T030 [P] Run `flutter analyze` across the repository and fix any warnings introduced by this feature
- [X] T031 [P] Run the full `flutter test` suite — 93/93 pass with `--concurrency=1` (default concurrency intermittently hangs/gets killed due to sqflite FFI contention across parallel test-runner isolates, unrelated to this feature's correctness; each file also passes individually under default concurrency) and confirm all tests (existing + new) pass
- [ ] T032 (open — no recorded result; carried over to OpenSpec backlog) Walk through `specs/005-favorites/quickstart.md` end-to-end on a live build and fill in its Validated section with results

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies
- **Foundational (Phase 2)**: Depends on Setup — BLOCKS every user story
- **US1 (Phase 3)** and **US2 (Phase 4)**: Both depend only on Foundational; independent of each other (US2's screen works with zero favorites, so it doesn't strictly need US1 to be demoed, though both are P1 and ship together as the MVP per plan.md)
- **US3 (Phase 5)**: Depends on US2 (needs the Favorites screen's tabs to exist to attach reorder controls to)
- **US4 (Phase 6)**: Depends on US2 (needs the Favorites screen's push-navigation, T022, in place)
- **Polish (Phase 7)**: Depends on all four user stories

### Parallel Opportunities

- T004 (DTOs) can run alongside T002/T003 (schema) — different files
- T006 and T008 can run in parallel once T005 lands
- T012, T013, T014, T015 can all run in parallel once T009 lands (T010/T011 touch the same file as each other, so those two are sequential)
- T016 and T017 can run in parallel; both feed T018
- T023, T026, T029 (test files) can run in parallel with adjacent implementation work once their dependencies land
- T030 and T031 can run in parallel

---

## Parallel Example: Phase 3 (User Story 1)

```text
# After T009 (FavoriteToggle widget) lands:
Task: "Add FavoriteToggle to recipe item cards in frontend/lib/features/recipes/recipe_list_section.dart"      # T012
Task: "Add FavoriteToggle to the recipe detail app bar in frontend/lib/features/recipes/recipe_view_screen.dart" # T013
Task: "Audit book screens for absence of a favorite toggle"                                                      # T014
Task: "Widget tests for FavoriteToggle in frontend/test/widgets/favorite_toggle_test.dart"                       # T015
```

---

## Implementation Strategy

### MVP First (US1 + US2)

1. Complete Phase 1 (Setup) and Phase 2 (Foundational)
2. Complete Phase 3 (US1) and Phase 4 (US2) — both P1, and together they are the smallest usable slice: mark favorites, browse them
3. **STOP and VALIDATE**: run quickstart.md steps 1–4 and 8–10
4. This is a demoable MVP

### Incremental Delivery

1. Foundation ready (Phases 1–2)
2. US1 + US2 → MVP (Phases 3–4) → validate
3. US3 → manual reordering (Phase 5) → validate
4. US4 → back-navigation/scroll polish (Phase 6) → validate
5. Polish (Phase 7) → analyze, full test suite, quickstart sign-off

---

## Notes

- [P] tasks touch different files and have no unmet dependencies among themselves
- Every `favorites_screen.dart` edit after its creation (T019) is sequential (same file) even where it isn't literally the same task
- Verify new/changed unit and widget tests fail (or don't yet exist) before implementing the behavior they cover, then pass after
- Stop at each phase checkpoint to validate that story independently before moving on
