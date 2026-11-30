import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:recetarios/app/providers.dart';
import 'package:recetarios/l10n/app_localizations.dart';

enum FavoriteKind { recipe, chapter }

/// Heart toggle shown on chapter/recipe cards and detail app bars (never on
/// books). Reflects and mutates the shared favorite-id-set providers so every
/// instance watching the same item stays in sync (FR-014/FR-015).
class FavoriteToggle extends ConsumerWidget {
  const FavoriteToggle({super.key, required this.id, required this.kind});

  final String id;
  final FavoriteKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final ids = kind == FavoriteKind.recipe
        ? ref.watch(favoriteRecipeIdsProvider)
        : ref.watch(favoriteChapterIdsProvider);
    final isFavorite = ids.value?.contains(id) ?? false;

    return IconButton(
      tooltip: isFavorite ? l10n.removeFromFavorites : l10n.addToFavorites,
      icon: Icon(
        isFavorite ? Icons.favorite : Icons.favorite_border,
        color: isFavorite ? Colors.red : null,
      ),
      onPressed: () => _toggle(ref, isFavorite),
    );
  }

  Future<void> _toggle(WidgetRef ref, bool isFavorite) async {
    final repo = ref.read(favoritesRepositoryProvider);
    if (kind == FavoriteKind.recipe) {
      await (isFavorite ? repo.removeRecipe(id) : repo.addRecipe(id));
      ref.invalidate(favoriteRecipeIdsProvider);
      ref.invalidate(favoriteRecipesProvider);
    } else {
      await (isFavorite ? repo.removeChapter(id) : repo.addChapter(id));
      ref.invalidate(favoriteChapterIdsProvider);
      ref.invalidate(favoriteChaptersProvider);
    }
  }
}
