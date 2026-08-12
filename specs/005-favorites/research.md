# Phase 0 Research: Favorites Section

## R1: Back-navigation to Favorites (FR-012, FR-013)

**Decision**: Do nothing special. Have the Favorites screen open a chapter/recipe by pushing its real, full hierarchical path (e.g. `context.push('/books/$bookId/chapters/$chapterId/recipes/$recipeId')`), exactly like every other list screen in the app already does.

**Rationale**: Every navigation call in the app today uses `context.push(...)` (verified in `book_list_screen.dart`, `chapter_list_screen.dart`, `recipe_list_section.dart`) — never `context.go(...)`. go_router's `push` adds a new page on top of the existing Navigator page stack; it does not replace or re-derive the stack from the URL's hierarchical shape. The system/AppBar back action pops exactly one page, revealing whatever page was on top *before* the push — i.e. wherever the user actually was, regardless of how deeply nested the pushed route's path looks. So if the Favorites screen is what's on screen when the user taps a favorited recipe, popping that recipe's route always lands back on the Favorites screen — no matter that the URL itself is `/books/:bookId/chapters/:chapterId/recipes/:recipeId`. This also transparently satisfies FR-013: if the user then drills further from that pushed chapter into one of its own recipes via the chapter's normal listing, that's just another `push` on top; popping it returns to the chapter (normal behavior), and popping again returns to Favorites — exactly the nesting the spec describes, with no bookkeeping code required.

**Alternatives considered**:
- A custom "opened from Favorites" flag threaded through route state, with an overridden back handler (`PopScope`) that redirects to `/favorites` instead of popping normally. Rejected: unnecessary — go_router's default push/pop already produces the required behavior; a custom override would only add a second, competing source of truth for "where does back go" and risk diverging from FR-013's "further navigation behaves normally" requirement.
- Switching the whole app to `go()`-based (declarative, URL-driven) navigation. Rejected: far larger blast radius than this feature justifies, and the existing push-based pattern already works correctly for this requirement.

## R2: Scroll-position restoration on return to Favorites (FR-014)

**Decision**: Keep the Favorites screen's list widgets alive underneath the pushed item screen (standard Flutter Navigator behavior — a pushed page does not dispose the pages below it), and avoid provider-invalidation patterns that would force the favorites list widget itself to be torn down and rebuilt from a loading state on return.

**Rationale**: Flutter's Navigator does not dispose widgets/State for pages that are merely covered by a newly pushed page — the Favorites screen's `State` (including any `ScrollController` it owns) stays alive and simply becomes visible again on pop, at whatever scroll offset it was left at. This is free, provided the implementation does not do something that discards it — e.g. gating the whole list on `asyncValue.when(loading: () => CircularProgressIndicator(), ...)`, which would swap out the underlying `ListView` (and its implicit `PrimaryScrollController`/position) for a spinner during any refresh that happens to fire while the screen is being revealed. The plan is to use a stable, explicit `ScrollController` on the tab views and structure data loading so a background refresh (e.g. after a favorite was toggled or reordered while the user was on the pushed detail screen) updates list *contents* without rebuilding the scrollable widget itself.

**Alternatives considered**:
- Manually capturing and restoring a scroll offset (`ScrollController.jumpTo`) keyed by favorite id on `didPopNext`/route observers. Rejected as the primary mechanism — more moving parts than necessary when the default Navigator behavior already preserves position; kept as a fallback only if a concrete case is found (e.g. list contents changed enough on return that the naturally-preserved *offset* no longer keeps the *item* visible — see FR-014's "item visible" wording, which is about the item staying on screen, not the raw pixel offset). If that fallback proves necessary, `Scrollable.ensureVisible` on the relevant item's key after restoring is the lighter-weight option over full offset bookkeeping.

## R3: Data shape for favorites

**Decision**: Two separate join tables, `favorite_recipes` and `favorite_chapters`, each with the target id as primary key and a `position INTEGER` column, `FOREIGN KEY ... ON DELETE CASCADE` into `recipes`/`chapters` respectively.

**Rationale**: The spec requires two independently ordered lists (Recipes tab, Chapters tab), and a recipe favorite can never need to "become" a chapter favorite or vice versa. A single polymorphic table (`favorites(item_type, item_id, position)`) would need either two nullable FK columns with a CHECK constraint, or no FK at all (losing `ON DELETE CASCADE` and risking orphaned rows — exactly what FR-011/SC-006 rule out). Two small dedicated tables match the existing schema's style (`books`/`chapters`/`recipes` are already separate tables, not a polymorphic "items" table) and get cascade-delete correctness from SQLite directly, consistent with how `chapters`/`recipes` already cascade off their parents.

**Alternatives considered**:
- A single `favorites` table with a `kind` discriminator column and two nullable FK columns. Rejected: no real benefit here (the two lists are never queried together in one call — the Favorites screen always asks for one tab's data at a time) and it complicates the FK/cascade story for no gain.
- A boolean `is_favorite` column directly on `chapters`/`recipes`. Rejected: cannot represent the required manual ordering (FR-008/FR-009) or "insert at top" (FR-010) without an extra ordering column anyway, and mixing favorites' ordering into the same `position` column already used for the item's real place in its book/chapter would conflict with that existing, unrelated ordering.

## R4: "Insert new favorite at top" ordering (FR-010)

**Decision**: On adding a favorite, shift existing rows' `position` up by one (`UPDATE favorite_recipes SET position = position + 1`) and insert the new row at `position = 0`, inside a single transaction — the same batch-update shape `reorderRecipes`/`reorderChapters` already use for manual reordering.

**Rationale**: Keeps `position` a dense, zero-based integer sequence at all times (matching the existing convention in `books`/`chapters`/`recipes`), so listing is a simple `ORDER BY position ASC` with no special-casing, and manual reordering (FR-008) can reuse the exact same "rewrite all positions from a reordered id list" approach already implemented for chapters/recipes (`reorderChapters`/`reorderRecipes`).

**Alternatives considered**:
- Negative/sparse position values (e.g. `MIN(position) - 1`) to avoid rewriting every row on insert. Rejected: favorites lists are expected to be small (tens of items), so the cost of shifting is negligible, and keeping positions dense/simple avoids introducing a second ordering convention alongside the existing dense one.

## R5: Half-height Favorites entry on the main page

**Decision**: Render the Favorites entry as its own widget placed above the existing `ResponsiveCardGrid` of books, not as a cell inside that grid.

**Rationale**: `ResponsiveCardGrid` is a `GridView.count` with a single shared `childAspectRatio` — every cell in a `GridView.count` has the same size by construction, so a genuinely half-height card cannot coexist as a cell inside the same grid as the normal book cards. Placing it as a separate leading element (sized independently, half the height of a normal card at the same width) satisfies "displays like a book card, but at half the normal card height" without fighting Flutter's uniform grid-cell sizing, and it naturally gives the "fixed position, first" behavior already assumed in spec.md's Assumptions section for free (it's simply not part of the reorderable book grid at all).

**Alternatives considered**:
- A custom variable-size grid (e.g. a staggered/masonry layout) so the Favorites card could sit inside the same grid at half height. Rejected: real added complexity (a new layout dependency or hand-rolled staggered grid) for a purely cosmetic gain, when a leading standalone widget reads the same to the user and is far simpler to build and test.

## R6: Heart-icon state consistency across screens (FR-015)

**Decision**: Two Riverpod providers exposing the current set of favorited ids (`Set<String>` of recipe ids, `Set<String>` of chapter ids), watched by every heart-icon widget and by the Favorites screen's list providers; toggling calls the repository then invalidates these providers (same `ref.invalidate(...)`-after-mutation pattern already used throughout the app, e.g. after reorder or import).

**Rationale**: Matches the existing state-management convention exactly (no caching/optimistic-update layer exists anywhere else in the app either) and guarantees every heart icon watching the provider rebuilds with the current state after any toggle, anywhere it happened.

**Alternatives considered**: A dedicated per-item `FutureProvider.family<bool, (String id, FavoriteKind kind)>` for each heart icon. Rejected: one query per visible card (a books/chapters grid can show dozens of cards) versus two small set-membership lookups shared across the whole screen; the set-based approach is both simpler and cheaper.
