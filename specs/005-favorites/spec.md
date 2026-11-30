# Feature Specification: Favorites Section

**Feature Branch**: `005-favorites`

**Created**: 2026-08-12

**Status**: Implemented (v1.4.0, commit ca230fc)

**Input**: User description: "Favorites section: a way to mark chapters and recipes as favorites and access them quickly from a dedicated section on the main page. The main page (book list) gains a 'Favorites' entry that displays like a book card, but at half the normal card height, using the app logo as its image instead of a cover photo. Every chapter and every recipe gets a heart icon (toggle) to add/remove it from favorites. Books themselves are not favoritable. Opening the Favorites section shows two separate sub-sections: favorite recipes and favorite chapters. Recipes are listed first (they are the more frequently accessed of the two). The favorite recipes sub-section defaults to the 'titles only' (compact) list view, same compact mode already used elsewhere in the app. Within each sub-section (recipes, chapters), the user can manually reorder the favorited items, same drag/reorder interaction pattern already used for chapters/recipes elsewhere in the app. By default, newly favorited items are inserted at the top of their sub-section's list (not appended at the bottom). Navigation: when a recipe or chapter was opened from the Favorites section, pressing back must return to the Favorites section — not to the chapter/book hierarchy that actually contains that item. Favoriting/unfavoriting doesn't move or copy the recipe/chapter — it stays in its original book/chapter location; favorites is just a quick-access shortcut list."

## Clarifications

### Session 2026-08-12

- Q: Should favorite recipes and favorite chapters display together as two stacked sub-sections on one screen, or as separately selectable views? → A: Separately selectable tabs — the Favorites screen shows "Recipes" and "Chapters" as top-level selectable tabs; the user picks one to view at a time, with Recipes selected by default.
- Q: When backing out of an item opened from Favorites, is it enough that the correct tab is shown, or must the previously selected item stay in view? → A: The selected item must stay in view — the Favorites section returns scrolled to the position where the item the user just came from is visible on screen, with no extra scrolling needed to find it again.

### Post-implementation changes (2026-08-12, recorded retroactively 2026-11-30)

- **Reordering uses drag-and-drop, not move-up/move-down menus.** Both Favorites tabs, and also the recipe list inside a chapter, use a press-and-hold drag handle (`ReorderHandle`, tooltip "Arrastrar para reordenar") on a `ReorderableListView`; the overflow menu on those rows was removed. Book and chapter grids keep the existing move-up/move-down menu. This supersedes the Assumption below that "no new drag-and-drop gesture is introduced".
- **Row layout.** To be reorderable, the Chapters tab and the detailed recipe list inside a chapter render as fixed-height horizontal cards (`ItemCard(horizontal: true)`: thumbnail, title, 2-line description) in a single column instead of the responsive grid. The Recipes tab and the chapter "titles only" view stay compact rows.
- **Heart toggle also on chapter-level recipe rows** (compact and detailed), alongside the drag handle.
- App version bumped to 1.4.0.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Mark and Unmark Favorites (Priority: P1)

As a home cook browsing my recipe books, I want to mark any chapter or recipe as a favorite with a single tap, so I can build a personal shortlist of the things I use most without moving or duplicating anything.

**Why this priority**: This is the data-entry point for the whole feature — nothing else is testable or useful until items can be favorited.

**Independent Test**: Open any chapter and any recipe, tap the heart icon on each, confirm the icon changes to its "favorited" state, then tap again to unfavorite and confirm it reverts. Verify the original chapter/recipe is untouched (same location, same content).

**Acceptance Scenarios**:

1. **Given** a chapter or recipe that is not a favorite, **When** the user taps its heart icon, **Then** the icon switches to the filled/active state and the item is added to favorites.
2. **Given** a chapter or recipe that is already a favorite, **When** the user taps its heart icon, **Then** the icon switches back to the outline/inactive state and the item is removed from favorites.
3. **Given** a book (not a chapter or recipe), **When** viewing it, **Then** no heart icon is offered — books cannot be favorited.
4. **Given** a favorited chapter or recipe, **When** viewed anywhere in the app (its own book/chapter listing, its detail view, or inside the Favorites section), **Then** its heart icon consistently reflects the current favorite state.

---

### User Story 2 - Browse Favorites From the Main Page (Priority: P1)

As a home cook with favorites marked, I want a dedicated Favorites entry on the main page that takes me straight to my favorited recipes and chapters, so I don't have to dig through the book hierarchy for the things I use most.

**Why this priority**: This is the payoff of marking favorites — without a way to see them together, User Story 1 has no value. Ships together with US1 as the feature's MVP.

**Independent Test**: With at least one favorite recipe and one favorite chapter, open the main page, confirm a "Favorites" card is present, tap it, and verify it opens a screen with "Recipes" and "Chapters" tabs — Recipes selected by default, showing the compact/titles-only list — and switching to the Chapters tab shows the favorited chapters.

**Acceptance Scenarios**:

1. **Given** the main page (book list), **When** it is displayed, **Then** a "Favorites" card is shown alongside the books, rendered at half the height of a normal book card and using the app logo in place of a cover image.
2. **Given** the Favorites card, **When** tapped, **Then** the Favorites section opens, showing "Recipes" and "Chapters" as top-level selectable tabs, with the Recipes tab selected by default.
3. **Given** the Recipes tab, **When** it is displayed, **Then** it defaults to the titles-only (compact) list view.
4. **Given** the Favorites section, **When** the user taps the Chapters tab, **Then** the view switches to show only the favorited chapters, and tapping Recipes again switches back.
5. **Given** no favorites exist yet, **When** the Favorites section is opened, **Then** each tab displays its own empty state rather than an error, and the Favorites card itself is still shown on the main page.
6. **Given** a favorited recipe or chapter, **When** shown in its tab, **Then** it displays its current title, description/cover, and reflects any edits made from elsewhere in the app.

---

### User Story 3 - Reorder Favorites (Priority: P2)

As a home cook with several favorites, I want to manually reorder the recipes and chapters within their favorites tab, so my most-used items sit exactly where I want them.

**Why this priority**: Valuable refinement once favorites exist and are browsable, but the feature is already usable without manual reordering (insertion order is a reasonable fallback).

**Independent Test**: With three or more favorite recipes, move one up and one down within the Recipes tab by dragging them with the drag handle, leave the Favorites section and return, and confirm the new order persisted. Repeat for the Chapters tab.

**Acceptance Scenarios**:

1. **Given** the Recipes tab with multiple items, **When** the user reorders them by drag-and-drop (drag handle), **Then** the new order is saved and persists across app restarts.
2. **Given** the Chapters tab with multiple items, **When** the user reorders them, **Then** the new order is saved independently of the Recipes tab's order.
3. **Given** a newly favorited recipe or chapter, **When** it is added, **Then** it is inserted at the top of its tab's list by default, ahead of previously favorited items.
4. **Given** the reordering within the Favorites section, **When** performed, **Then** it has no effect on the item's position within its actual book/chapter (the two orderings are independent).

---

### User Story 4 - Favorites-Aware Back Navigation (Priority: P2)

As a home cook who jumped into a recipe or chapter from the Favorites section, I want the back button to return me to Favorites with the item I came from still in view, so I don't get dropped into an unrelated part of the book hierarchy, and don't have to re-scroll to find where I was.

**Why this priority**: A navigation-correctness fix that makes the shortcut genuinely convenient; without it, Favorites still works but feels disorienting on the way back out.

**Independent Test**: From the Favorites section, open a favorited recipe that lives three levels deep in some book (book → chapter → sub-chapter → recipe). Press back once and confirm the app returns to the Favorites section, not to the sub-chapter's listing. Separately, with enough favorite recipes to require scrolling, scroll down, open one near the bottom, and press back — confirm that recipe is visible on screen without scrolling again.

**Acceptance Scenarios**:

1. **Given** a recipe opened directly from the Favorites section, **When** the user presses back, **Then** the app returns to the Favorites section, on the tab and scroll position where that recipe is visible without further scrolling.
2. **Given** a chapter opened directly from the Favorites section, **When** the user presses back, **Then** the app returns to the Favorites section, on the tab and scroll position where that chapter is visible without further scrolling.
3. **Given** a chapter opened from Favorites, **When** the user then navigates further within that chapter (e.g., opens one of its recipes or sub-chapters through the normal listing), **Then** that further navigation behaves normally (standard back returns to the chapter just visited), and only backing out past the originally-opened chapter returns to Favorites with that chapter back in view.
4. **Given** a recipe or chapter opened normally (from its actual book/chapter listing, not from Favorites), **When** the user presses back, **Then** existing navigation behavior is unchanged.
5. **Given** a long list of favorites requiring scrolling, **When** the user scrolls down, opens an item near the bottom, and presses back, **Then** the Favorites section is shown already scrolled so that item is visible, without the user needing to scroll to find it.

---

### Edge Cases

- Favoriting a chapter or recipe that is later deleted from its book: the favorite entry is removed automatically (no dangling/broken entries in the Favorites section).
- Restoring or replacing the whole library (import) removes favorites for anything not present in the restored data, consistent with how the rest of the library is replaced.
- A chapter and one of its own sub-chapters or recipes can each independently be favorited or not — favoriting a parent chapter has no effect on its children's favorite state, and vice versa.
- Unfavoriting the last remaining favorite in a tab leaves that tab showing its empty state; the Favorites card remains on the main page.
- The Favorites card itself is never favoritable, editable, deletable, or reorderable among the books — it is a fixed, permanent entry.
- Tapping the heart icon repeatedly in quick succession leaves the favorite in a consistent final state matching the last tap (no duplicate entries, no lost toggle).

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The system MUST allow any chapter or recipe to be marked or unmarked as a favorite via a heart-icon toggle, independent of its location in the book hierarchy.
- **FR-002**: The system MUST NOT offer a favorite toggle for books.
- **FR-003**: Favoriting or unfavoriting an item MUST NOT change its title, content, or position within its containing book/chapter — favorites is a reference list only.
- **FR-004**: The main page MUST display a permanent "Favorites" entry alongside the book list, rendered at half the height of a normal book card and using the application's logo as its image.
- **FR-005**: The Favorites entry MUST NOT be favoritable, editable, deletable, or included in book reordering.
- **FR-006**: Opening the Favorites entry MUST present "Recipes" and "Chapters" as two top-level, independently selectable tabs (only one visible at a time), with the Recipes tab selected by default.
- **FR-007**: The Recipes tab MUST default to the titles-only (compact) list view already used elsewhere in the app.
- **FR-008**: The system MUST let the user manually reorder items within each favorites tab independently, by drag-and-drop from a drag handle on each row (see Post-implementation changes).
- **FR-009**: Reordering within a favorites tab MUST be independent of, and MUST NOT alter, the item's position within its actual containing book/chapter.
- **FR-010**: A newly favorited item MUST be inserted at the top of its tab's list by default.
- **FR-011**: When a chapter or recipe is deleted, the system MUST also remove any corresponding favorite entry.
- **FR-012**: When a recipe or chapter is opened directly from the Favorites section, the system MUST make the Favorites section the back-navigation target for that item, overriding the item's normal book/chapter back path.
- **FR-013**: Navigation performed from within an item that was opened from Favorites (e.g., drilling further into a chapter's own sub-chapters or recipes) MUST follow normal back-navigation behavior for that deeper navigation, resolving back to Favorites only when backing out past the originally-opened item.
- **FR-014**: When back-navigation resolves to the Favorites section (per FR-012/FR-013), the system MUST restore the tab and scroll position the item was opened from, so the item the user came from is visible on screen without additional scrolling.
- **FR-015**: The heart-icon toggle state MUST be shown consistently for a given chapter or recipe everywhere it appears (its own listing, its detail view, and the Favorites section).
- **FR-016**: Replacing the library (full import) MUST leave no favorite entries referencing chapters or recipes that no longer exist after the replace.

### Key Entities

- **Favorite**: A reference from the library to a chapter or a recipe, recording that it has been marked as a favorite, which tab it belongs to (Recipes or Chapters), and its manual position within that tab's ordering. Not a copy of the underlying chapter/recipe — deleting the favorite never deletes the item, and deleting the item always removes the favorite.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A user can mark or unmark any chapter or recipe as a favorite in a single tap, from anywhere that item is shown.
- **SC-002**: From the main page, a user can reach any favorited recipe in exactly two taps (Favorites card, then the item), and any favorited chapter in exactly three taps (Favorites card, Chapters tab, then the item).
- **SC-003**: 100% of favorited recipes and chapters that still exist in the library appear in the Favorites section with correct, current titles and images.
- **SC-004**: After reordering favorites, the new order is still correct after closing and reopening the app.
- **SC-005**: Backing out of a recipe or chapter opened from Favorites returns the user to the Favorites section in a single back action, every time, with that item already visible on screen — no scrolling required to relocate it, regardless of list length.
- **SC-006**: Deleting a favorited chapter or recipe leaves zero orphaned entries in the Favorites section.

## Assumptions

- The Favorites entry is always visible on the main page once the feature ships, even with zero favorites, and shows an empty state per tab in that case (there is no way to hide or remove the entry itself).
- The Favorites entry occupies a fixed position in the main page's grid (first) and does not participate in the manual book reordering used for regular books.
- "Chapter" includes sub-chapters at any nesting depth — the heart toggle and favorites behavior apply the same way regardless of nesting level.
- ~~The reordering interaction reuses the app's existing move-up/move-down control pattern (no new drag-and-drop gesture is introduced).~~ Superseded: drag-and-drop was introduced (see Post-implementation changes).
- The Chapters tab uses non-compact cards (horizontal thumbnail + title + description rows, so they can be drag-reordered), since only the Recipes tab was specified as defaulting to titles-only.
- The Recipes-tab default (FR-006) applies only when entering Favorites fresh from the main page's Favorites card. It does not apply when back-navigation returns to Favorites from an item (FR-014) — that case restores whichever tab and scroll position the item was opened from, even if it was the Chapters tab.
- Favorites are local to the device's library, consistent with the rest of the data (no separate sync/export format beyond what the existing library backup/restore already covers).
- A chapter reachable via multiple paths is not a supported scenario (matches the existing data model, where each chapter/recipe has exactly one parent), so "the book/chapter hierarchy that actually contains that item" is always unambiguous.
