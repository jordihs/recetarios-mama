import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:recetarios/app/providers.dart';
import 'package:recetarios/l10n/app_localizations.dart';
import 'package:recetarios/widgets/favorite_toggle.dart';
import 'package:recetarios/widgets/item_card.dart';
import 'package:recetarios/widgets/reorder_handle.dart';

/// Two-tab quick-access screen (Recipes, Chapters — Recipes selected by
/// default). Reachable only from the main page's [FavoritesCard]. Items are
/// opened by pushing their real hierarchical route, which is what makes
/// back-navigation resolve here automatically (spec 005 research.md R1).
class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.favorites),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.recipes),
              Tab(text: l10n.chapters),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _FavoriteRecipesTab(),
            _FavoriteChaptersTab(),
          ],
        ),
      ),
    );
  }
}

class _FavoriteRecipesTab extends ConsumerWidget {
  const _FavoriteRecipesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final favorites = ref.watch(favoriteRecipesProvider);

    return favorites.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('$error')),
      data: (items) {
        if (items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l10n.noFavoriteRecipes, textAlign: TextAlign.center),
            ),
          );
        }
        return ReorderableListView.builder(
          buildDefaultDragHandles: false,
          padding: const EdgeInsets.all(12),
          itemCount: items.length,
          itemBuilder: (context, i) {
            final fav = items[i];
            return ItemCard(
              key: ValueKey(fav.item.id),
              compact: true,
              title: fav.item.title,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FavoriteToggle(id: fav.item.id, kind: FavoriteKind.recipe),
                  ReorderHandle(index: i),
                ],
              ),
              onTap: () => context
                  .push('/books/${fav.bookId}/chapters/${fav.chapterId}/recipes/${fav.item.id}'),
            );
          },
          onReorderItem: (oldIndex, newIndex) async {
            final ids = reorderedIds(
              items.map((f) => f.item.id).toList(),
              oldIndex,
              newIndex,
            );
            await ref.read(favoritesRepositoryProvider).reorderRecipes(ids);
            ref.invalidate(favoriteRecipesProvider);
          },
        );
      },
    );
  }
}

class _FavoriteChaptersTab extends ConsumerWidget {
  const _FavoriteChaptersTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final favorites = ref.watch(favoriteChaptersProvider);

    return favorites.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(child: Text('$error')),
      data: (items) {
        if (items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l10n.noFavoriteChapters, textAlign: TextAlign.center),
            ),
          );
        }
        final imageStore = ref.watch(imageStoreProvider);
        return ReorderableListView.builder(
          buildDefaultDragHandles: false,
          padding: const EdgeInsets.all(12),
          itemCount: items.length,
          itemBuilder: (context, i) => ItemCard(
            key: ValueKey(items[i].item.id),
            horizontal: true,
            title: items[i].item.title,
            description: items[i].item.description,
            imageFilePath: items[i].item.image == null
                ? null
                : imageStore.pathFor(items[i].item.image!),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FavoriteToggle(id: items[i].item.id, kind: FavoriteKind.chapter),
                ReorderHandle(index: i),
              ],
            ),
            onTap: () => context.push('/books/${items[i].bookId}/chapters/${items[i].item.id}'),
          ),
          onReorderItem: (oldIndex, newIndex) async {
            final ids = reorderedIds(
              items.map((f) => f.item.id).toList(),
              oldIndex,
              newIndex,
            );
            await ref.read(favoritesRepositoryProvider).reorderChapters(ids);
            ref.invalidate(favoriteChaptersProvider);
          },
        );
      },
    );
  }
}
