import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:recetarios/data/local/legacy_importer.dart';

import '../helpers/test_database.dart';

// ------------------------------------------------------------------ helpers

String _makeJson({
  String title = 'Mi recetario',
  List<Map<String, dynamic>>? chapters,
  List<Map<String, dynamic>>? contenido,
}) {
  return jsonEncode({
    'RECETARIO': {
      'TITULO': title,
      if (contenido != null)
        'INTRODUCCION': {'CONTENIDO': contenido},
      if (chapters != null) 'CAPITULO': chapters,
    },
  });
}

Map<String, dynamic> _chapter(String name,
    {List<Map<String, dynamic>>? recipes,
    List<Map<String, dynamic>>? subchapters}) {
  return {
    '@attributes': {'nombre': name},
    if (recipes != null) 'RECETA': recipes,
    if (subchapters != null) 'CAPITULO': subchapters,
  };
}

Map<String, dynamic> _recipe(String title,
    {String? preparation, String? note}) {
  return {
    'TITULO': title,
    '@attributes': {},
    'INGREDIENTES': {'@attributes': {}, 'GRUPO': []},
    if (preparation != null) 'PREPARACION': [preparation],
    if (note != null) 'NOTA': [note],
  };
}

// ---------------------------------------------------------------------- tests

void main() {
  late TestDatabaseFixture fix;
  setUp(() async => fix = await openTestDatabase());
  tearDown(() async => fix.dispose());

  // ----------------------------------------------------------------- inspect

  group('inspect', () {
    test('returns title and no collision for a fresh database', () async {
      final result =
          await fix.legacyImporter.inspect(_makeJson(title: 'Sopas'));
      expect(result['book_title'], 'Sopas');
      expect(result['collision'], isFalse);
    });

    test('detects collision when same title already exists', () async {
      await fix.repo.createBook(title: 'Postres');
      final result =
          await fix.legacyImporter.inspect(_makeJson(title: 'Postres'));
      expect(result['collision'], isTrue);
    });

    test('throws on invalid JSON', () async {
      expect(
        () => fix.legacyImporter.inspect('{ not json }'),
        throwsA(isA<LegacyImportException>()
            .having((e) => e.code, 'code', 'legacy_invalid_format')),
      );
    });

    test('throws when RECETARIO node is missing', () async {
      expect(
        () => fix.legacyImporter.inspect(jsonEncode({'OTHER': {}})),
        throwsA(isA<LegacyImportException>()
            .having((e) => e.code, 'code', 'legacy_invalid_format')),
      );
    });

    test('throws when TITULO is empty', () async {
      expect(
        () => fix.legacyImporter
            .inspect(jsonEncode({'RECETARIO': {'TITULO': '  '}})),
        throwsA(isA<LegacyImportException>()),
      );
    });
  });

  // -------------------------------------------------------------------- run

  group('run', () {
    test('creates book with one chapter and one recipe', () async {
      final json = _makeJson(
        title: 'Ensaladas',
        chapters: [
          _chapter('Verano',
              recipes: [_recipe('Ensalada griega')]),
        ],
      );

      final report =
          await fix.legacyImporter.run(json, '', 'keep_both');

      expect(report.bookTitle, 'Ensaladas');
      expect(report.chapters, 1);
      expect(report.recipes, 1);

      final books = await fix.repo.listBooks();
      expect(books.length, 1);
      expect(books.first.title, 'Ensaladas');

      final chapters = await fix.repo.listChapters(books.first.id);
      expect(chapters.first.title, 'Verano');

      final recipes = await fix.repo.listRecipes(chapters.first.id);
      expect(recipes.first.title, 'Ensalada griega');
    });

    test('maps introduction CONTENIDO to markdown presentation', () async {
      final json = _makeJson(
        title: 'Sopas',
        contenido: [
          {'tipo': 'TITULO', 'texto': 'Historia de las sopas'},
          {'tipo': 'PARRAFO', 'texto': 'Las sopas son muy antiguas.'},
        ],
      );

      await fix.legacyImporter.run(json, '', 'keep_both');

      final book = await fix.repo.getBook(
          (await fix.repo.listBooks()).first.id);
      expect(book.presentation, contains('Historia de las sopas'));
      expect(book.presentation, contains('Las sopas son muy antiguas.'));
    });

    test('NOTA blocks become the book note field, not presentation', () async {
      final json = _makeJson(
        title: 'Carnes',
        contenido: [
          {'tipo': 'PARRAFO', 'texto': 'Texto principal.'},
          {'tipo': 'NOTA', 'texto': 'Esta es la nota.'},
        ],
      );

      await fix.legacyImporter.run(json, '', 'keep_both');

      final book = await fix.repo.getBook(
          (await fix.repo.listBooks()).first.id);
      expect(book.presentation, isNot(contains('Esta es la nota.')));
      expect(book.note, contains('Esta es la nota.'));
    });

    test('recipe preparation lines are joined as paragraphs', () async {
      final json = _makeJson(
        title: 'Libro',
        chapters: [
          _chapter('Cap', recipes: [
            {
              'TITULO': 'Gazpacho',
              '@attributes': {},
              'INGREDIENTES': {'@attributes': {}, 'GRUPO': []},
              'PREPARACION': ['Pelar los tomates.', 'Triturar todo.'],
            }
          ]),
        ],
      );

      await fix.legacyImporter.run(json, '', 'keep_both');

      final book = (await fix.repo.listBooks()).first;
      final ch = (await fix.repo.listChapters(book.id)).first;
      final recipe =
          await fix.repo.getRecipe((await fix.repo.listRecipes(ch.id)).first.id);
      expect(recipe.preparation, contains('Pelar los tomates.'));
      expect(recipe.preparation, contains('Triturar todo.'));
    });

    test('nested chapters are imported correctly', () async {
      final json = _makeJson(
        title: 'Libro',
        chapters: [
          _chapter('Padre', subchapters: [
            _chapter('Hijo', recipes: [_recipe('Receta anidada')]),
          ]),
        ],
      );

      final report = await fix.legacyImporter.run(json, '', 'keep_both');
      expect(report.chapters, 2);
      expect(report.recipes, 1);

      final book = (await fix.repo.listBooks()).first;
      final roots = await fix.repo.listChapters(book.id);
      expect(roots.length, 1);
      expect(roots.first.title, 'Padre');

      final children =
          await fix.repo.listChapters(book.id, parentChapterId: roots.first.id);
      expect(children.first.title, 'Hijo');
    });

    test('onCollision=replace removes the existing book first', () async {
      await fix.repo.createBook(title: 'Sopas');

      final json = _makeJson(
        title: 'Sopas',
        chapters: [_chapter('Invierno', recipes: [_recipe('Caldo')])],
      );
      await fix.legacyImporter.run(json, '', 'replace');

      final books = await fix.repo.listBooks();
      expect(books.length, 1,
          reason: 'replace must not leave duplicates');
      final ch = await fix.repo.listChapters(books.first.id);
      expect(ch.first.title, 'Invierno');
    });

    test('onCollision=keep_both creates a duplicate book', () async {
      await fix.repo.createBook(title: 'Sopas');

      await fix.legacyImporter
          .run(_makeJson(title: 'Sopas'), '', 'keep_both');

      expect((await fix.repo.listBooks()).length, 2);
    });
  });
}
