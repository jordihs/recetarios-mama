# Phase 1 Data Model: Favorites Section

## Schema changes

Database schema version bumps from `2` to `3` (`AppDatabase._version` in `frontend/lib/data/local/app_database.dart`). `_upgradeSchema` gains an `if (oldVersion < 3)` branch that creates the two tables below (fresh installs get them directly in `_createSchema`).

### `favorite_recipes`

| Column | Type | Notes |
|---|---|---|
| `recipe_id` | `TEXT PRIMARY KEY` | `REFERENCES recipes(id) ON DELETE CASCADE` |
| `position` | `INTEGER NOT NULL DEFAULT 0` | Dense, zero-based; independent of `recipes.position` |
| `created_at` | `TEXT NOT NULL DEFAULT (datetime('now'))` | Diagnostic only, not used for ordering |

### `favorite_chapters`

| Column | Type | Notes |
|---|---|---|
| `chapter_id` | `TEXT PRIMARY KEY` | `REFERENCES chapters(id) ON DELETE CASCADE` |
| `position` | `INTEGER NOT NULL DEFAULT 0` | Dense, zero-based; independent of `chapters.position` |
| `created_at` | `TEXT NOT NULL DEFAULT (datetime('now'))` | Diagnostic only, not used for ordering |

No changes to `books`, `chapters`, `recipes`, `images`, `settings`, or `recipe_fts`.

**Cascade correctness (FR-011, SC-006)**: deleting a chapter or recipe (existing `deleteChapter`/`deleteRecipe`, and the cascade that already fires when a book is deleted) automatically removes any matching row here via the FK — no application-level cleanup code needed, the same way `chapters`/`recipes` already cascade off `books`/`chapters` today.

**Library replace (FR-016)**: `ArchiveService.importReplace` already does `DELETE FROM books` inside its transaction, which cascades through `chapters` → `recipes` → (new) `favorite_chapters`/`favorite_recipes`. Freshly imported chapters/recipes start with no favorites (the `.recetarios` archive format does not carry favorite state) — consistent with "no orphaned entries after replace."

## DTOs (`frontend/lib/data/models.dart`)

Two small additions alongside the existing `ItemSummary`:

```dart
/// A favorited recipe as shown in the Favorites screen's Recipes tab,
/// carrying the ids needed to push its real detail route.
class FavoriteRecipeItem {
  FavoriteRecipeItem({required this.item, required this.bookId, required this.chapterId});
  final ItemSummary item; // id/title/image of the recipe itself
  final String bookId;
  final String chapterId;
}

/// A favorited chapter as shown in the Favorites screen's Chapters tab.
class FavoriteChapterItem {
  FavoriteChapterItem({required this.item, required this.bookId});
  final ItemSummary item; // id/title/image of the chapter itself
  final String bookId;
}
```

`item` reuses the existing `ItemSummary` (id, title, image, description) so the Favorites screen can hand its rows straight to the existing `ItemCard` widget, same as every other list screen.

## Query shapes (`LocalRepository`)

Listing joins the favorites table with its target table to pick up current title/image/description and the ids needed for navigation, ordered by the favorite's own `position`:

```sql
-- favorite recipes, with navigation target ids
SELECT r.id, r.title, r.image, c.id AS chapter_id, c.book_id, fr.position
FROM favorite_recipes fr
JOIN recipes r ON r.id = fr.recipe_id
JOIN chapters c ON c.id = r.chapter_id
ORDER BY fr.position ASC;

-- favorite chapters, with navigation target id
SELECT c.id, c.title, c.cover_image, c.book_id, fc.position
FROM favorite_chapters fc
JOIN chapters c ON c.id = fc.chapter_id
ORDER BY fc.position ASC;
```

Because both tables carry `ON DELETE CASCADE`, these joins never surface a dangling row — a chapter/recipe present in the favorites table is guaranteed to still exist in its target table.

## State: which ids are currently favorited

Two Riverpod providers (see [research.md](./research.md) R6) expose just the id sets, for the heart-icon toggles scattered across list/detail screens:

```dart
final favoriteRecipeIdsProvider = FutureProvider<Set<String>>(...);   // SELECT recipe_id FROM favorite_recipes
final favoriteChapterIdsProvider = FutureProvider<Set<String>>(...);  // SELECT chapter_id FROM favorite_chapters
```

## Ordering semantics

- **New favorite → top** (FR-010): insert transaction shifts existing `position` values +1, then inserts the new row at `position = 0` (see [research.md](./research.md) R4).
- **Manual reorder** (FR-008/FR-009): given a fully reordered list of ids (from the Favorites screen's drag-and-drop reordering — originally planned as move-up/move-down — same persistence shape as `reorderChapters`/`reorderRecipes`), rewrite `position` to the list index for every id, in one batch — identical shape to the existing `reorderChapters`/`reorderRecipes` methods, just targeting `favorite_chapters`/`favorite_recipes` and with no `book_id`/`chapter_id` scoping (favorites are a single flat list per tab, not scoped per parent).
