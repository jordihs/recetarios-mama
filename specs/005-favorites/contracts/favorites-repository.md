# Contract: Favorites Data Layer

This app has no REST API (removed in feature 004 — v1.3.0 local data layer); "contracts" here means the Dart method surface `FavoritesRepository` exposes to the UI layer, mirroring how `BooksRepository`/`ChaptersRepository`/`RecipesRepository` wrap `LocalRepository` today.

## `LocalRepository` additions (`frontend/lib/data/local/local_repository.dart`)

```dart
// ------------------------------------------------------------- favorites

Future<List<FavoriteRecipeItem>> listFavoriteRecipes();
Future<List<FavoriteChapterItem>> listFavoriteChapters();

Future<Set<String>> favoriteRecipeIds();
Future<Set<String>> favoriteChapterIds();

Future<void> addFavoriteRecipe(String recipeId);     // insert at top (R4); no-op if already favorited
Future<void> removeFavoriteRecipe(String recipeId);  // no-op if not favorited

Future<void> addFavoriteChapter(String chapterId);
Future<void> removeFavoriteChapter(String chapterId);

Future<void> reorderFavoriteRecipes(List<String> recipeIds);
Future<void> reorderFavoriteChapters(List<String> chapterIds);
```

### Behavior notes

- `addFavoriteRecipe`/`addFavoriteChapter`: transactional shift-then-insert per [research.md](../research.md) R4. Idempotent — favoriting an already-favorited item leaves its position unchanged (no reordering side effect from a redundant toggle, per the spec's edge case on rapid repeated taps).
- `removeFavoriteRecipe`/`removeFavoriteChapter`: plain delete by primary key; does not renumber remaining positions (gaps in `position` are harmless since listing only depends on relative order, and the next `reorder*` call rewrites all positions densely anyway).
- `reorderFavoriteRecipes`/`reorderFavoriteChapters`: same shape as the existing `reorderChapters`/`reorderRecipes` — takes the full ordered id list and rewrites `position` to the list index for each, in one `Batch`.
- `listFavoriteRecipes`/`listFavoriteChapters`: return the join described in [data-model.md](../data-model.md), ordered by `position ASC`. These drive the Favorites screen's two tabs directly.
- `favoriteRecipeIds`/`favoriteChapterIds`: cheap id-only queries backing the heart-icon toggle state (research.md R6) — not used by the Favorites screen itself, which already gets full rows from `listFavoriteRecipes`/`listFavoriteChapters`.

## `FavoritesRepository` (`frontend/lib/data/favorites_repository.dart`) — NEW

Thin pass-through wrapper, matching the existing `BooksRepository`/`ChaptersRepository`/`RecipesRepository` pattern exactly (no logic beyond delegation):

```dart
class FavoritesRepository {
  FavoritesRepository(this._repo);
  final LocalRepository _repo;

  Future<List<FavoriteRecipeItem>> listRecipes() => _repo.listFavoriteRecipes();
  Future<List<FavoriteChapterItem>> listChapters() => _repo.listFavoriteChapters();

  Future<Set<String>> recipeIds() => _repo.favoriteRecipeIds();
  Future<Set<String>> chapterIds() => _repo.favoriteChapterIds();

  Future<void> addRecipe(String recipeId) => _repo.addFavoriteRecipe(recipeId);
  Future<void> removeRecipe(String recipeId) => _repo.removeFavoriteRecipe(recipeId);
  Future<void> addChapter(String chapterId) => _repo.addFavoriteChapter(chapterId);
  Future<void> removeChapter(String chapterId) => _repo.removeFavoriteChapter(chapterId);

  Future<void> reorderRecipes(List<String> ids) => _repo.reorderFavoriteRecipes(ids);
  Future<void> reorderChapters(List<String> ids) => _repo.reorderFavoriteChapters(ids);
}
```

## Riverpod providers (`frontend/lib/app/providers.dart`)

```dart
final favoritesRepositoryProvider = Provider<FavoritesRepository>(
  (ref) => FavoritesRepository(ref.watch(repositoryProvider)),
);

final favoriteRecipesProvider = FutureProvider<List<FavoriteRecipeItem>>(
  (ref) => ref.watch(favoritesRepositoryProvider).listRecipes(),
);
final favoriteChaptersProvider = FutureProvider<List<FavoriteChapterItem>>(
  (ref) => ref.watch(favoritesRepositoryProvider).listChapters(),
);

final favoriteRecipeIdsProvider = FutureProvider<Set<String>>(
  (ref) => ref.watch(favoritesRepositoryProvider).recipeIds(),
);
final favoriteChapterIdsProvider = FutureProvider<Set<String>>(
  (ref) => ref.watch(favoritesRepositoryProvider).chapterIds(),
);
```

Toggling a favorite (from a heart icon anywhere, or from the Favorites screen itself) calls the repository, then `ref.invalidate(...)` on the four providers above — the same invalidate-after-mutation pattern already used everywhere else in the app (e.g. `ref.invalidate(recipeListProvider(chapterId))` after a reorder).

## Router (`frontend/lib/app/router.dart`)

One new route:

```dart
GoRoute(path: '/favorites', builder: (context, state) => const FavoritesScreen()),
```

No path parameters — the screen reads its data entirely from the providers above. Opening a favorited item pushes its real existing route (`/books/:bookId/chapters/:chapterId` or `/books/:bookId/chapters/:chapterId/recipes/:recipeId`) exactly as today's chapter/recipe list screens already do, which is what makes back-navigation resolve to Favorites automatically (research.md R1).
