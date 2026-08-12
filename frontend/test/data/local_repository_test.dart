import 'package:flutter_test/flutter_test.dart';
import 'package:recetarios/data/local/local_repository.dart';

import '../helpers/test_database.dart';

void main() {
  late TestDatabaseFixture fix;
  setUp(() async => fix = await openTestDatabase());
  tearDown(() async => fix.dispose());

  // ---------------------------------------------------------------- books

  group('books', () {
    test('listBooks returns empty initially', () async {
      expect(await fix.repo.listBooks(), isEmpty);
    });

    test('createBook and getBook round-trip', () async {
      final book = await fix.repo.createBook(
        title: 'Cocina española',
        presentation: '## Intro\n\nTexto de presentación.',
        note: 'Una nota',
      );
      expect(book.title, 'Cocina española');
      expect(book.presentation, contains('Intro'));
      expect(book.note, 'Una nota');

      final fetched = await fix.repo.getBook(book.id);
      expect(fetched.id, book.id);
      expect(fetched.title, book.title);
    });

    test('listBooks returns books in position order', () async {
      final a = await fix.repo.createBook(title: 'A');
      final b = await fix.repo.createBook(title: 'B');
      final c = await fix.repo.createBook(title: 'C');

      await fix.repo.reorderBooks([c.id, a.id, b.id]);

      final list = await fix.repo.listBooks();
      expect(list.map((b) => b.title), orderedEquals(['C', 'A', 'B']));
    });

    test('updateBook persists changes', () async {
      final book = await fix.repo.createBook(title: 'Antiguo');
      await fix.repo.updateBook(book.id, title: 'Nuevo', presentation: 'Actualizado');
      final updated = await fix.repo.getBook(book.id);
      expect(updated.title, 'Nuevo');
      expect(updated.presentation, 'Actualizado');
    });

    test('deleteBook removes the book', () async {
      final book = await fix.repo.createBook(title: 'Borrar');
      await fix.repo.deleteBook(book.id);
      expect(await fix.repo.listBooks(), isEmpty);
    });

    test('deleteBook cascades to chapters and recipes', () async {
      final book = await fix.repo.createBook(title: 'Libro');
      final chapter = await fix.repo.createChapter(book.id, title: 'Cap');
      await fix.repo.createRecipe(chapter.id, {'title': 'Receta'});

      await fix.repo.deleteBook(book.id);

      // Chapters and recipes must also be gone (cascade via FK).
      expect(await fix.repo.listChapters(book.id), isEmpty);
      expect(await fix.repo.listRecipes(chapter.id), isEmpty);
    });
  });

  // -------------------------------------------------------------- chapters

  group('chapters', () {
    late String bookId;
    setUp(() async {
      bookId = (await fix.repo.createBook(title: 'Libro')).id;
    });

    test('createChapter and listChapters', () async {
      await fix.repo.createChapter(bookId, title: 'Cap A');
      await fix.repo.createChapter(bookId, title: 'Cap B');

      final list = await fix.repo.listChapters(bookId);
      expect(list.length, 2);
      expect(list.map((c) => c.title), containsAll(['Cap A', 'Cap B']));
    });

    test('nested chapters appear under parent only', () async {
      final parent =
          await fix.repo.createChapter(bookId, title: 'Padre');
      await fix.repo.createChapter(bookId,
          title: 'Hijo', parentChapterId: parent.id);

      final roots = await fix.repo.listChapters(bookId);
      expect(roots.length, 1);
      expect(roots.first.title, 'Padre');

      final children =
          await fix.repo.listChapters(bookId, parentChapterId: parent.id);
      expect(children.length, 1);
      expect(children.first.title, 'Hijo');
    });

    test('deleteChapter cascades to recipes', () async {
      final ch = await fix.repo.createChapter(bookId, title: 'Cap');
      await fix.repo.createRecipe(ch.id, {'title': 'Receta'});

      await fix.repo.deleteChapter(ch.id);

      expect(await fix.repo.listRecipes(ch.id), isEmpty);
    });

    test('reorderChapters changes position order', () async {
      final a = await fix.repo.createChapter(bookId, title: 'A');
      final b = await fix.repo.createChapter(bookId, title: 'B');
      final c = await fix.repo.createChapter(bookId, title: 'C');

      await fix.repo.reorderChapters(bookId, null, [c.id, a.id, b.id]);

      final list = await fix.repo.listChapters(bookId);
      expect(list.map((c) => c.title), orderedEquals(['C', 'A', 'B']));
    });
  });

  // --------------------------------------------------------------- recipes

  group('recipes', () {
    late String chapterId;
    setUp(() async {
      final book = await fix.repo.createBook(title: 'Libro');
      chapterId =
          (await fix.repo.createChapter(book.id, title: 'Cap')).id;
    });

    test('createRecipe and listRecipes', () async {
      await fix.repo.createRecipe(chapterId, {'title': 'Tortilla'});
      await fix.repo.createRecipe(chapterId, {'title': 'Paella'});

      final list = await fix.repo.listRecipes(chapterId);
      expect(list.length, 2);
      expect(list.map((r) => r.title), containsAll(['Tortilla', 'Paella']));
    });

    test('getRecipe returns correct detail', () async {
      final recipe = await fix.repo.createRecipe(chapterId, {
        'title': 'Gazpacho',
        'introduction': 'Sopa fría.',
        'preparation': 'Triturar los ingredientes.',
        'note': 'Servir frío.',
      });
      final fetched = await fix.repo.getRecipe(recipe.id);
      expect(fetched.title, 'Gazpacho');
      expect(fetched.introduction, 'Sopa fría.');
      expect(fetched.preparation, 'Triturar los ingredientes.');
      expect(fetched.note, 'Servir frío.');
    });

    test('updateRecipe persists changes', () async {
      final r = await fix.repo.createRecipe(chapterId, {'title': 'Viejo'});
      await fix.repo.updateRecipe(r.id, {'title': 'Nuevo', 'preparation': 'Nuevo paso.'});
      final updated = await fix.repo.getRecipe(r.id);
      expect(updated.title, 'Nuevo');
      expect(updated.preparation, 'Nuevo paso.');
    });

    test('deleteRecipe removes it', () async {
      final r = await fix.repo.createRecipe(chapterId, {'title': 'Borrar'});
      await fix.repo.deleteRecipe(r.id);
      expect(await fix.repo.listRecipes(chapterId), isEmpty);
    });

    test('reorderRecipes changes position order', () async {
      final a = await fix.repo.createRecipe(chapterId, {'title': 'A'});
      final b = await fix.repo.createRecipe(chapterId, {'title': 'B'});
      final c = await fix.repo.createRecipe(chapterId, {'title': 'C'});

      await fix.repo.reorderRecipes(chapterId, [c.id, a.id, b.id]);

      final list = await fix.repo.listRecipes(chapterId);
      expect(list.map((r) => r.title), orderedEquals(['C', 'A', 'B']));
    });
  });

  // ---------------------------------------------------------------- search

  group('search', () {
    late String chapterId;
    setUp(() async {
      final book = await fix.repo.createBook(title: 'Libro');
      chapterId = (await fix.repo.createChapter(book.id, title: 'Cap')).id;
    });

    test('finds recipe by title', () async {
      await fix.repo.createRecipe(chapterId,
          {'title': 'Tortilla de patatas', 'preparation': 'Freír y cuajar.'});

      final results = await fix.repo.search('tortilla');
      expect(results.length, 1);
      expect(results.first.title, 'Tortilla de patatas');
    });

    test('finds recipe by preparation text', () async {
      await fix.repo.createRecipe(chapterId, {
        'title': 'Ensalada',
        'preparation': 'Mezclar las verduras con aceite de oliva.',
      });

      final results = await fix.repo.search('verduras');
      expect(results.length, 1);
      expect(results.first.title, 'Ensalada');
    });

    test('returns empty for no matches', () async {
      await fix.repo.createRecipe(chapterId, {'title': 'Gazpacho'});
      expect(await fix.repo.search('paella'), isEmpty);
    });

    test('search is case-insensitive', () async {
      await fix.repo.createRecipe(chapterId, {'title': 'Paella valenciana'});
      expect(await fix.repo.search('PAELLA'), isNotEmpty);
    });

    test('deleteRecipe removes it from FTS', () async {
      final r = await fix.repo.createRecipe(chapterId, {'title': 'Caldo'});
      expect(await fix.repo.search('caldo'), isNotEmpty);
      await fix.repo.deleteRecipe(r.id);
      expect(await fix.repo.search('caldo'), isEmpty);
    });

    test('rebuildFts restores search after bulk insert', () async {
      // Simulate a bulk import that bypasses the FTS upsert path.
      await fix.db.db.insert('recipes', {
        'id': 'r1',
        'chapter_id': chapterId,
        'title': 'Fabada asturiana',
        'introduction': '',
        'ingredients': '{"servings":null,"groups":[]}',
        'preparation': 'Cocer las fabes.',
        'position': 0,
      });

      // Before rebuild, the recipe is not searchable.
      expect(await fix.repo.search('fabada'), isEmpty);

      await fix.repo.rebuildFts();

      expect(await fix.repo.search('fabada'), isNotEmpty);
    });
  });

  // -------------------------------------------------------------- favorites

  group('favorites', () {
    late String bookId;
    late String chapterId;
    setUp(() async {
      bookId = (await fix.repo.createBook(title: 'Libro')).id;
      chapterId = (await fix.repo.createChapter(bookId, title: 'Cap')).id;
    });

    test('listFavoriteRecipes and listFavoriteChapters are empty initially', () async {
      expect(await fix.repo.listFavoriteRecipes(), isEmpty);
      expect(await fix.repo.listFavoriteChapters(), isEmpty);
      expect(await fix.repo.favoriteRecipeIds(), isEmpty);
      expect(await fix.repo.favoriteChapterIds(), isEmpty);
    });

    test('addFavoriteRecipe adds it, with navigation ids resolved', () async {
      final r = await fix.repo.createRecipe(chapterId, {'title': 'Tortilla'});
      await fix.repo.addFavoriteRecipe(r.id);

      expect(await fix.repo.favoriteRecipeIds(), {r.id});
      final list = await fix.repo.listFavoriteRecipes();
      expect(list.length, 1);
      expect(list.first.item.id, r.id);
      expect(list.first.chapterId, chapterId);
      expect(list.first.bookId, bookId);
    });

    test('addFavoriteChapter adds it, with navigation id resolved', () async {
      await fix.repo.addFavoriteChapter(chapterId);

      expect(await fix.repo.favoriteChapterIds(), {chapterId});
      final list = await fix.repo.listFavoriteChapters();
      expect(list.length, 1);
      expect(list.first.item.id, chapterId);
      expect(list.first.bookId, bookId);
    });

    test('removeFavoriteRecipe removes it', () async {
      final r = await fix.repo.createRecipe(chapterId, {'title': 'Tortilla'});
      await fix.repo.addFavoriteRecipe(r.id);
      await fix.repo.removeFavoriteRecipe(r.id);

      expect(await fix.repo.listFavoriteRecipes(), isEmpty);
    });

    test('addFavoriteRecipe is idempotent and does not reorder on re-add', () async {
      final a = await fix.repo.createRecipe(chapterId, {'title': 'A'});
      final b = await fix.repo.createRecipe(chapterId, {'title': 'B'});
      await fix.repo.addFavoriteRecipe(a.id);
      await fix.repo.addFavoriteRecipe(b.id);
      // Re-adding an already-favorited item must not move it.
      await fix.repo.addFavoriteRecipe(a.id);

      final list = await fix.repo.listFavoriteRecipes();
      expect(list.map((f) => f.item.title), orderedEquals(['B', 'A']));
    });

    test('new favorites are inserted at the top', () async {
      final a = await fix.repo.createRecipe(chapterId, {'title': 'A'});
      final b = await fix.repo.createRecipe(chapterId, {'title': 'B'});
      final c = await fix.repo.createRecipe(chapterId, {'title': 'C'});
      await fix.repo.addFavoriteRecipe(a.id);
      await fix.repo.addFavoriteRecipe(b.id);
      await fix.repo.addFavoriteRecipe(c.id);

      final list = await fix.repo.listFavoriteRecipes();
      expect(list.map((f) => f.item.title), orderedEquals(['C', 'B', 'A']));
    });

    test('reorderFavoriteRecipes changes and persists position order', () async {
      final a = await fix.repo.createRecipe(chapterId, {'title': 'A'});
      final b = await fix.repo.createRecipe(chapterId, {'title': 'B'});
      final c = await fix.repo.createRecipe(chapterId, {'title': 'C'});
      await fix.repo.addFavoriteRecipe(a.id);
      await fix.repo.addFavoriteRecipe(b.id);
      await fix.repo.addFavoriteRecipe(c.id);

      await fix.repo.reorderFavoriteRecipes([a.id, b.id, c.id]);

      final list = await fix.repo.listFavoriteRecipes();
      expect(list.map((f) => f.item.title), orderedEquals(['A', 'B', 'C']));
    });

    test('reorderFavoriteChapters changes order independently of recipes', () async {
      final ca = await fix.repo.createChapter(bookId, title: 'CA');
      final cb = await fix.repo.createChapter(bookId, title: 'CB');
      await fix.repo.addFavoriteChapter(ca.id);
      await fix.repo.addFavoriteChapter(cb.id);

      await fix.repo.reorderFavoriteChapters([ca.id, cb.id]);

      final list = await fix.repo.listFavoriteChapters();
      expect(list.map((f) => f.item.title), orderedEquals(['CA', 'CB']));
    });

    test('deleting a favorited recipe removes its favorite entry', () async {
      final r = await fix.repo.createRecipe(chapterId, {'title': 'Tortilla'});
      await fix.repo.addFavoriteRecipe(r.id);

      await fix.repo.deleteRecipe(r.id);

      expect(await fix.repo.listFavoriteRecipes(), isEmpty);
    });

    test('deleting a favorited chapter removes its favorite entry', () async {
      await fix.repo.addFavoriteChapter(chapterId);

      await fix.repo.deleteChapter(chapterId);

      expect(await fix.repo.listFavoriteChapters(), isEmpty);
    });

    test('reordered positions persist for a fresh repository instance over the same db',
        () async {
      final a = await fix.repo.createRecipe(chapterId, {'title': 'A'});
      final b = await fix.repo.createRecipe(chapterId, {'title': 'B'});
      await fix.repo.addFavoriteRecipe(a.id);
      await fix.repo.addFavoriteRecipe(b.id);
      await fix.repo.reorderFavoriteRecipes([a.id, b.id]);

      // Simulate an app restart: a brand-new LocalRepository over the same
      // underlying database, with no in-memory state carried over.
      final restarted = LocalRepository(fix.db);
      final list = await restarted.listFavoriteRecipes();
      expect(list.map((f) => f.item.title), orderedEquals(['A', 'B']));
    });

    test('deleting a book cascades to favorites of its chapters/recipes', () async {
      final r = await fix.repo.createRecipe(chapterId, {'title': 'Tortilla'});
      await fix.repo.addFavoriteRecipe(r.id);
      await fix.repo.addFavoriteChapter(chapterId);

      await fix.repo.deleteBook(bookId);

      expect(await fix.repo.listFavoriteRecipes(), isEmpty);
      expect(await fix.repo.listFavoriteChapters(), isEmpty);
    });
  });
}
