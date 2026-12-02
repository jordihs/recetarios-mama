// Book (.libro) and recipe (.receta) files (openspec/specs/book-recipe-exchange),
// on real in-memory databases: `fix` is the library files are exported from
// (and sometimes imported back into); `other` is a second, separate library.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart' hide ArchiveException;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:recetarios/data/local/archive_service.dart';
import 'package:recetarios/data/local/item_file_service.dart';

import '../helpers/test_database.dart';

void main() {
  late TestDatabaseFixture fix;
  late TestDatabaseFixture other;
  late ItemFileService files;
  late ItemFileService otherFiles;
  late Directory outDir;

  setUp(() async {
    fix = await openTestDatabase();
    other = await openTestDatabase();
    files = ItemFileService(fix.db, fix.imageStore, fix.repo);
    otherFiles = ItemFileService(other.db, other.imageStore, other.repo);
    outDir = await Directory.systemTemp.createTemp('recetarios_items_');
  });
  tearDown(() async {
    await fix.dispose();
    await other.dispose();
    await outDir.delete(recursive: true);
  });

  Future<String> pngHash(TestDatabaseFixture f, int n) async =>
      (await f.imageStore.ingest(img.encodePng(img.Image(width: 4 + n, height: 4 + n))))['hash']
          as String;

  /// Cocina › Arroces › Paellas › [Arroz negro, Paella (photo), Fideuá]; and
  /// the book Postres › Flanes › Flan.
  Future<({String cocina, String postres, String arroces, String paellas, String paella})>
  seed() async {
    final photo = await pngHash(fix, 1);
    final cocina = await fix.repo.createBook(title: 'Cocina');
    final arroces = await fix.repo.createChapter(cocina.id, title: 'Arroces');
    final paellas = await fix.repo.createChapter(
      cocina.id,
      title: 'Paellas',
      parentChapterId: arroces.id,
    );
    await fix.repo.createRecipe(paellas.id, {'title': 'Arroz negro', 'preparation': 'Tinta.'});
    final paella = await fix.repo.createRecipe(paellas.id, {
      'title': 'Paella',
      'image': photo,
      'preparation': 'Sofreír y añadir el azafrán.',
    });
    await fix.repo.createRecipe(paellas.id, {'title': 'Fideuá', 'preparation': 'Fideos.'});
    final postres = await fix.repo.createBook(title: 'Postres');
    final flanes = await fix.repo.createChapter(postres.id, title: 'Flanes');
    await fix.repo.createRecipe(flanes.id, {'title': 'Flan', 'image': await pngHash(fix, 2)});
    return (
      cocina: cocina.id,
      postres: postres.id,
      arroces: arroces.id,
      paellas: paellas.id,
      paella: paella.id,
    );
  }

  Future<Uint8List> exportBook(String bookId) async {
    final path = '${outDir.path}/libro.libro';
    await files.exportBook(bookId, path);
    return File(path).readAsBytes();
  }

  Future<Uint8List> exportRecipe(String recipeId) async {
    final path = '${outDir.path}/receta.receta';
    await files.exportRecipe(recipeId, path);
    return File(path).readAsBytes();
  }

  Future<List<String>> bookTitles(TestDatabaseFixture f) async =>
      (await f.repo.listBooks()).map((b) => b.title).toList();

  Future<List<String>> recipeTitles(TestDatabaseFixture f, String chapterId) async =>
      (await f.repo.listRecipes(chapterId)).map((r) => r.title).toList();

  test('book-recipe-exchange: exported files hold only their own item', () async {
    final s = await seed();

    final book = ZipDecoder().decodeBytes(await exportBook(s.cocina));
    final manifest =
        jsonDecode(utf8.decode(book.findFile('libro.json')!.content as List<int>))
            as Map<String, dynamic>;
    expect(manifest['format_version'], 1);
    expect(manifest['kind'], 'libro');
    expect(manifest['book']['title'], 'Cocina');
    expect(jsonEncode(manifest), isNot(contains('Flan')));
    expect(
      book.files.where((f) => f.name.startsWith('images/')),
      hasLength(1),
      reason: 'only the Paella photo, not the Flan one',
    );

    final recipe = ZipDecoder().decodeBytes(await exportRecipe(s.paella));
    final r =
        jsonDecode(utf8.decode(recipe.findFile('receta.json')!.content as List<int>))
            as Map<String, dynamic>;
    expect(r['kind'], 'receta');
    expect(r['recipe']['title'], 'Paella');
    expect(r['origin']['book'], {'id': s.cocina, 'title': 'Cocina'});
    expect(r['origin']['chapters'], [
      {'id': s.arroces, 'title': 'Arroces'},
      {'id': s.paellas, 'title': 'Paellas'},
    ]);
    expect(recipe.files.where((f) => f.name.startsWith('images/')), hasLength(1));
  });

  test('book-recipe-exchange: Import a new book', () async {
    final s = await seed();
    final bytes = await exportBook(s.cocina);
    await other.repo.createBook(title: 'Otro');

    final file = await otherFiles.readBook(bytes);
    expect(await otherFiles.findBook(file), isNull);
    await otherFiles.importBook(file);

    expect(await bookTitles(other), ['Otro', 'Cocina']);
    final cocina = (await other.repo.listBooks()).last;
    final arroces = (await other.repo.listChapters(cocina.id)).single;
    expect(arroces.title, 'Arroces');
    final paellas = (await other.repo.listChapters(cocina.id, parentChapterId: arroces.id)).single;
    expect(await recipeTitles(other, paellas.id), ['Arroz negro', 'Paella', 'Fideuá']);
    final paella = await other.repo.getRecipe((await other.repo.listRecipes(paellas.id))[1].id);
    expect(other.imageStore.pathFor(paella.image!), isNotNull, reason: 'photo imported');
  });

  test('book-recipe-exchange: Replace an existing book', () async {
    final s = await seed();
    final bytes = await exportBook(s.cocina);
    // Change the library's copy after exporting.
    await fix.repo.createChapter(s.cocina, title: 'Extra');
    await fix.repo.updateRecipe(s.paella, {'title': 'Paella cambiada'});

    final file = await files.readBook(bytes);
    expect(await files.findBook(file), s.cocina);
    await files.importBook(file, replaceBookId: s.cocina);

    expect(await bookTitles(fix), ['Cocina', 'Postres'], reason: 'same place, Postres untouched');
    final cocina = (await fix.repo.listBooks()).first;
    expect((await fix.repo.listChapters(cocina.id)).map((c) => c.title), ['Arroces']);
    expect(await recipeTitles(fix, s.paellas), ['Arroz negro', 'Paella', 'Fideuá']);
    final postres = (await fix.repo.listChapters(s.postres)).single;
    expect(await recipeTitles(fix, postres.id), ['Flan']);

    // A separately built library matches the book by title.
    final mine = await other.repo.createBook(title: ' cocina ');
    expect(await otherFiles.findBook(await otherFiles.readBook(bytes)), mine.id);
  });

  test('book-recipe-exchange: Keep both books', () async {
    final s = await seed();
    final bytes = await exportBook(s.cocina);

    await files.importBook(await files.readBook(bytes));

    expect(await bookTitles(fix), ['Cocina', 'Postres', 'Cocina']);
    final books = await fix.repo.listBooks();
    expect(books.first.id, s.cocina, reason: 'the existing book keeps its id');
    final copy = books.last;
    expect(copy.id, isNot(s.cocina));
    final copyArroces = (await fix.repo.listChapters(copy.id)).single;
    expect(copyArroces.id, isNot(s.arroces));
    final copyPaellas = (await fix.repo.listChapters(
      copy.id,
      parentChapterId: copyArroces.id,
    )).single;
    expect(copyPaellas.id, isNot(s.paellas));
    expect(await recipeTitles(fix, copyPaellas.id), ['Arroz negro', 'Paella', 'Fideuá']);
    expect(
      (await fix.repo.listRecipes(copyPaellas.id)).map((r) => r.id),
      isNot(contains(s.paella)),
    );
    expect(await recipeTitles(fix, s.paellas), [
      'Arroz negro',
      'Paella',
      'Fideuá',
    ], reason: 'the existing book is unchanged');
  });

  test('book-recipe-exchange: Original chapter missing', () async {
    final s = await seed();
    final bytes = await exportRecipe(s.paella);
    // A separately built library: same book and first chapter titles, new ids.
    final cocina = await other.repo.createBook(title: 'Cocina');
    final arroces = await other.repo.createChapter(cocina.id, title: 'ARROCES');
    await other.repo.createChapter(cocina.id, title: 'Otros', parentChapterId: arroces.id);

    final file = await otherFiles.readRecipe(bytes);
    expect(await otherFiles.findRecipeBook(file), cocina.id);
    final path = await otherFiles.resolveChapterPath(cocina.id, file);
    expect(path.chapterId, arroces.id);
    expect(path.missing, ['Paellas']);

    await otherFiles.importRecipe(file, bookId: cocina.id);
    final subs = await other.repo.listChapters(cocina.id, parentChapterId: arroces.id);
    expect(subs.map((c) => c.title), ['Otros', 'Paellas'], reason: 'created at the end');
    expect(await recipeTitles(other, subs.last.id), ['Paella']);
  });

  test('book-recipe-exchange: Chosen chapter', () async {
    final s = await seed();
    final bytes = await exportRecipe(s.paella);
    final flanes = (await fix.repo.listChapters(s.postres)).single;

    await files.importRecipe(
      await files.readRecipe(bytes),
      bookId: s.postres,
      chapterId: flanes.id,
    );

    expect(await recipeTitles(fix, flanes.id), ['Flan', 'Paella']);
    expect(await recipeTitles(fix, s.paellas), ['Arroz negro', 'Paella', 'Fideuá']);
  });

  test('book-recipe-exchange: Replace a recipe', () async {
    final s = await seed();
    await fix.repo.addFavoriteRecipe(s.paella);
    final bytes = await exportRecipe(s.paella);
    await fix.repo.updateRecipe(s.paella, {'preparation': 'Versión local.'});

    final file = await files.readRecipe(bytes);
    final path = await files.resolveChapterPath(s.cocina, file);
    expect(path.chapterId, s.paellas);
    expect(path.missing, isEmpty);
    expect(await files.findDuplicateRecipe(s.paellas, file), s.paella);
    await files.importRecipe(file, bookId: s.cocina, replaceRecipeId: s.paella);

    expect(await recipeTitles(fix, s.paellas), ['Arroz negro', 'Paella', 'Fideuá']);
    final paella = await fix.repo.getRecipe(s.paella);
    expect(paella.preparation, 'Sofreír y añadir el azafrán.');
    expect(await fix.repo.favoriteRecipeIds(), {s.paella});
  });

  test('book-recipe-exchange: Keep both recipes', () async {
    final s = await seed();
    final bytes = await exportRecipe(s.paella);

    await files.importRecipe(await files.readRecipe(bytes), bookId: s.cocina);

    final recipes = await fix.repo.listRecipes(s.paellas);
    expect(recipes.map((r) => r.title), ['Arroz negro', 'Paella', 'Fideuá', 'Paella']);
    expect(recipes[1].id, s.paella, reason: 'the existing recipe is unchanged');
    expect(recipes.last.id, isNot(s.paella));
  });

  test('book-recipe-exchange: Search after import', () async {
    final s = await seed();
    final bytes = await exportRecipe(s.paella);
    final book = await other.repo.createBook(title: 'Mi libro');

    await otherFiles.importRecipe(await otherFiles.readRecipe(bytes), bookId: book.id);

    expect((await other.repo.search('azafrán')).map((r) => r.title), ['Paella']);
  });

  test('book-recipe-exchange: Favourites after replacing a book', () async {
    final s = await seed();
    await fix.repo.addFavoriteRecipe(s.paella);
    await fix.repo.addFavoriteChapter(s.arroces);
    final bytes = await exportBook(s.cocina);

    await files.importBook(await files.readBook(bytes), replaceBookId: s.cocina);

    expect(await fix.repo.favoriteRecipeIds(), {s.paella});
    expect(await fix.repo.favoriteChapterIds(), {s.arroces});
  });

  test('book-recipe-exchange: Recipe file picked as a book', () async {
    final s = await seed();
    final recipe = await exportRecipe(s.paella);
    final book = await exportBook(s.cocina);

    await expectLater(
      files.readBook(recipe),
      throwsA(
        isA<ArchiveException>().having((e) => e.message, 'message', 'El archivo no es un libro'),
      ),
    );
    await expectLater(
      files.readRecipe(book),
      throwsA(
        isA<ArchiveException>().having((e) => e.message, 'message', 'El archivo no es una receta'),
      ),
    );
    await expectLater(
      files.readBook(Uint8List.fromList(utf8.encode('esto no es un zip'))),
      throwsA(isA<ArchiveException>().having((e) => e.message, 'message', 'Archivo dañado')),
    );
    expect(await bookTitles(fix), ['Cocina', 'Postres']);
  });

  test('book-recipe-exchange: Newer format', () async {
    final manifest = utf8.encode(jsonEncode({'format_version': 2, 'kind': 'libro', 'book': {}}));
    final archive = Archive()..addFile(ArchiveFile('libro.json', manifest.length, manifest));
    final bytes = Uint8List.fromList(ZipEncoder().encode(archive));

    await expectLater(
      files.readBook(bytes),
      throwsA(
        isA<ArchiveException>().having(
          (e) => e.message,
          'message',
          'Versión de archivo no compatible: 2',
        ),
      ),
    );
    expect(await bookTitles(fix), isEmpty);
  });
}
