import 'package:recetarios/data/local/local_repository.dart';
import 'package:recetarios/data/models.dart';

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
