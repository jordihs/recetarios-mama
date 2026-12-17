import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;
import 'package:go_router/go_router.dart';

import 'package:recetarios/app/providers.dart';
import 'package:recetarios/data/models.dart';
import 'package:recetarios/data/recipes_repository.dart';
import 'package:recetarios/features/recipes/recipe_actions.dart';
import 'package:recetarios/l10n/app_localizations.dart';
import 'package:recetarios/widgets/favorite_toggle.dart';
import 'package:recetarios/widgets/item_card.dart';
import 'package:recetarios/widgets/reorder_handle.dart';

final recipesRepositoryProvider = Provider<RecipesRepository>(
  (ref) => RecipesRepository(ref.watch(repositoryProvider)),
);

final recipeListProvider = FutureProvider.family<List<ItemSummary>, String>(
  (ref, chapterId) => ref.watch(recipesRepositoryProvider).list(chapterId),
);

final titlesOnlyProvider = StateProvider.family<bool, String>((ref, chapterId) => false);

class RecipeListSection extends ConsumerWidget {
  const RecipeListSection({super.key, required this.bookId, required this.chapterId});

  final String bookId;
  final String chapterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final recipes = ref.watch(recipeListProvider(chapterId));
    final titlesOnly = ref.watch(titlesOnlyProvider(chapterId));

    return recipes.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: Text('$error')),
      ),
      data: (items) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            // Wraps instead of overflowing on a phone (library-browsing: "Recipe
            // list modes"): on a wide screen both groups share one line with the
            // switch on the right; when they don't fit, the switch group moves to
            // a second line, and the title and button wrap too if needed.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  children: [
                    Text(l10n.recipes, style: Theme.of(context).textTheme.titleMedium),
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 18),
                      label: Text(l10n.addRecipe),
                      onPressed: () =>
                          createRecipeFlow(context, ref, bookId: bookId, chapterId: chapterId),
                    ),
                  ],
                ),
                if (items.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Tooltip(
                        message: titlesOnly ? l10n.detailedView : l10n.titlesOnly,
                        child: Semantics(
                          label: titlesOnly ? l10n.detailedView : l10n.titlesOnly,
                          child: Switch(
                            value: titlesOnly,
                            onChanged: (value) =>
                                ref.read(titlesOnlyProvider(chapterId).notifier).state = value,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(l10n.titlesOnly),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(child: Text(l10n.noRecipes)),
            )
          else if (titlesOnly)
            _TitleRows(items: items, bookId: bookId, chapterId: chapterId)
          else
            _RecipeGrid(items: items, bookId: bookId, chapterId: chapterId),
        ],
      ),
    );
  }
}

class _TitleRows extends ConsumerWidget {
  const _TitleRows({required this.items, required this.bookId, required this.chapterId});

  final List<ItemSummary> items;
  final String bookId;
  final String chapterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (context, i) => ItemCard(
        key: ValueKey(items[i].id),
        compact: true,
        title: items[i].title,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FavoriteToggle(id: items[i].id, kind: FavoriteKind.recipe),
            ReorderHandle(index: i),
          ],
        ),
        onTap: () =>
            context.push('/books/$bookId/chapters/$chapterId/recipes/${items[i].id}'),
      ),
      onReorderItem: (oldIndex, newIndex) =>
          _reorder(ref, chapterId, items, oldIndex, newIndex),
    );
  }
}

class _RecipeGrid extends ConsumerWidget {
  const _RecipeGrid({required this.items, required this.bookId, required this.chapterId});

  final List<ItemSummary> items;
  final String bookId;
  final String chapterId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final imageStore = ref.watch(imageStoreProvider);
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (context, i) => ItemCard(
        key: ValueKey(items[i].id),
        horizontal: true,
        title: items[i].title,
        description: items[i].description,
        imageFilePath: items[i].image == null ? null : imageStore.pathFor(items[i].image!),
        onTap: () => context.push('/books/$bookId/chapters/$chapterId/recipes/${items[i].id}'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FavoriteToggle(id: items[i].id, kind: FavoriteKind.recipe),
            ReorderHandle(index: i),
          ],
        ),
      ),
      onReorderItem: (oldIndex, newIndex) =>
          _reorder(ref, chapterId, items, oldIndex, newIndex),
    );
  }
}

Future<void> _reorder(
  WidgetRef ref,
  String chapterId,
  List<ItemSummary> items,
  int oldIndex,
  int newIndex,
) async {
  final ids = reorderedIds(items.map((e) => e.id).toList(), oldIndex, newIndex);
  await ref.read(recipesRepositoryProvider).reorder(chapterId, ids);
  ref.invalidate(recipeListProvider(chapterId));
}
