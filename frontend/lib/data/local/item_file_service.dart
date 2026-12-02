// Single book (.libro) and recipe (.receta) files: export, validation, matching
// against the library, and import (openspec/specs/book-recipe-exchange).
//
// Both are ZIP archives like the whole-library `.recetarios`: a manifest
// (`libro.json` / `receta.json`, format version 1, with a `kind`) and the
// images the item references under `images/`. Imports are two-step: read and
// validate the file, find what it matches in the library (so the screens can
// ask the user), then import, writing everything in one transaction.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:archive/archive_io.dart' hide ArchiveException;
import 'package:sqflite/sqflite.dart';

import 'package:recetarios/data/local/app_database.dart';
import 'package:recetarios/data/local/archive_service.dart';
import 'package:recetarios/data/local/image_store.dart';
import 'package:recetarios/data/local/library_json.dart' as lj;
import 'package:recetarios/data/local/local_repository.dart';

const _formatVersion = 1;

/// A validated `.libro` file.
class BookFile {
  BookFile._(this.book, this._archive);

  /// A book file with no images, for widget tests with a fake service.
  @visibleForTesting
  BookFile.forTest(this.book) : _archive = Archive();
  final Map<String, dynamic> book;
  final Archive _archive;
  String get id => book['id'] as String? ?? '';
  String get title => book['title'] as String? ?? '';
}

/// One chapter on a recipe's origin path.
typedef OriginChapter = ({String id, String title});

/// A validated `.receta` file.
class RecipeFile {
  RecipeFile._(this.recipe, this.originBook, this.originChapters, this._archive);
  final Map<String, dynamic> recipe;

  /// The book and chapters (top level first) the recipe was exported from.
  final OriginChapter originBook;
  final List<OriginChapter> originChapters;
  final Archive _archive;
  String get id => recipe['id'] as String? ?? '';
  String get title => recipe['title'] as String? ?? '';
}

/// Where a recipe's origin path leads in a book: the deepest chapter that
/// exists (null if not even the first level does) and the titles of the
/// levels below it that would have to be created.
class ChapterPath {
  const ChapterPath(this.chapterId, this.missing);
  final String? chapterId;
  final List<String> missing;
}

class ItemFileService {
  ItemFileService(AppDatabase appDb, ImageStore imageStore, LocalRepository repo)
    : _db = appDb.db,
      _imageStore = imageStore,
      _repo = repo;

  final Database _db;
  final ImageStore _imageStore;
  final LocalRepository _repo;

  // ---------------------------------------------------------------- export

  Future<void> exportBook(String bookId, String path) async {
    final row = (await _db.query('books', where: 'id = ?', whereArgs: [bookId])).single;
    final book = await lj.exportBook(_db, row);
    await _writeZip(path, 'libro.json', {'kind': 'libro', 'book': book}, lj.bookImageHashes(book));
  }

  Future<void> exportRecipe(String recipeId, String path) async {
    final row = (await _db.query('recipes', where: 'id = ?', whereArgs: [recipeId])).single;
    // The chapter path, from the recipe's chapter up to the top level.
    final chapters = <OriginChapter>[];
    String? chapterId = row['chapter_id'] as String;
    String? bookId;
    while (chapterId != null) {
      final ch = (await _db.query('chapters', where: 'id = ?', whereArgs: [chapterId])).single;
      chapters.insert(0, (id: chapterId, title: ch['title'] as String));
      bookId = ch['book_id'] as String;
      chapterId = ch['parent_chapter_id'] as String?;
    }
    final book = (await _db.query('books', where: 'id = ?', whereArgs: [bookId])).single;
    final recipe = lj.exportRecipe(row);
    await _writeZip(path, 'receta.json', {
      'kind': 'receta',
      'origin': {
        'book': {'id': bookId, 'title': book['title']},
        'chapters': [
          for (final c in chapters) {'id': c.id, 'title': c.title},
        ],
      },
      'recipe': recipe,
    }, lj.recipeImageHashes(recipe));
  }

  Future<void> _writeZip(
    String path,
    String manifestName,
    Map<String, dynamic> content,
    Set<String> images,
  ) async {
    final manifest = utf8.encode(jsonEncode({'format_version': _formatVersion, ...content}));
    final encoder = ZipFileEncoder()..create(path);
    encoder.addArchiveFile(ArchiveFile(manifestName, manifest.length, manifest));
    await addImagesToZip(encoder, _imageStore, images);
    encoder.closeSync();
  }

  // ---------------------------------------------------------------- reading

  /// [readBook] on the file at [path] (as picked for import).
  Future<BookFile> readBookFile(String path) async => readBook(await File(path).readAsBytes());

  /// [readRecipe] on the file at [path] (as picked for import).
  Future<RecipeFile> readRecipeFile(String path) async =>
      readRecipe(await File(path).readAsBytes());

  /// Parses and validates a `.libro` file; throws [ArchiveException] with a
  /// Spanish message otherwise. Writes nothing.
  Future<BookFile> readBook(Uint8List bytes) async {
    final (archive, manifest) = _read(bytes, 'libro.json', 'libro', 'El archivo no es un libro');
    final book = manifest['book'];
    if (book is! Map) throw _damaged();
    return BookFile._(book.cast<String, dynamic>(), archive);
  }

  /// Parses and validates a `.receta` file; throws [ArchiveException] with a
  /// Spanish message otherwise. Writes nothing.
  Future<RecipeFile> readRecipe(Uint8List bytes) async {
    final (archive, manifest) = _read(
      bytes,
      'receta.json',
      'receta',
      'El archivo no es una receta',
    );
    try {
      final origin = (manifest['origin'] as Map).cast<String, dynamic>();
      OriginChapter item(dynamic m) =>
          (id: (m as Map)['id'] as String? ?? '', title: m['title'] as String? ?? '');
      final chapters = [for (final c in origin['chapters'] as List) item(c)];
      if (chapters.isEmpty) throw _damaged();
      return RecipeFile._(
        (manifest['recipe'] as Map).cast<String, dynamic>(),
        item(origin['book']),
        chapters,
        archive,
      );
    } on ArchiveException {
      rethrow;
    } catch (_) {
      throw _damaged();
    }
  }

  (Archive, Map<String, dynamic>) _read(
    Uint8List bytes,
    String manifestName,
    String kind,
    String wrongKind,
  ) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (_) {
      throw _damaged();
    }
    // Bytes that aren't a ZIP at all decode as an empty archive.
    if (archive.files.isEmpty) throw _damaged();
    final file = archive.findFile(manifestName);
    if (file == null) throw ArchiveException('item_wrong_kind', wrongKind);
    final Map<String, dynamic> manifest;
    try {
      manifest = (jsonDecode(utf8.decode(file.content as List<int>)) as Map)
          .cast<String, dynamic>();
    } catch (_) {
      throw _damaged();
    }
    if (manifest['kind'] != kind) throw ArchiveException('item_wrong_kind', wrongKind);
    final version = manifest['format_version'];
    if (version != _formatVersion) {
      throw ArchiveException(
        'archive_unsupported_version',
        'Versión de archivo no compatible: $version',
      );
    }
    return (archive, manifest);
  }

  ArchiveException _damaged() => ArchiveException('archive_invalid', 'Archivo dañado');

  // ---------------------------------------------------------------- matching

  static String _norm(String s) => s.trim().toLowerCase();

  /// The row among [rows] with [id], else the first whose title matches.
  static String? _match(List<Map<String, Object?>> rows, String id, String title) {
    for (final r in rows) {
      if (id.isNotEmpty && r['id'] == id) return id;
    }
    for (final r in rows) {
      if (_norm(r['title'] as String) == _norm(title)) return r['id'] as String;
    }
    return null;
  }

  Future<List<Map<String, Object?>>> _books(DatabaseExecutor db) =>
      db.query('books', orderBy: 'position ASC, rowid ASC');

  Future<List<Map<String, Object?>>> _chapters(
    DatabaseExecutor db,
    String bookId,
    String? parentId,
  ) => db.query(
    'chapters',
    where: parentId == null
        ? 'book_id = ? AND parent_chapter_id IS NULL'
        : 'book_id = ? AND parent_chapter_id = ?',
    whereArgs: parentId == null ? [bookId] : [bookId, parentId],
    orderBy: 'position ASC, rowid ASC',
  );

  /// The library's book matching the file's book (same id, else same title).
  Future<String?> findBook(BookFile file) async => _match(await _books(_db), file.id, file.title);

  /// The library's book matching the recipe's original book.
  Future<String?> findRecipeBook(RecipeFile file) async =>
      _match(await _books(_db), file.originBook.id, file.originBook.title);

  /// Follows the recipe's origin chapter path in [bookId], level by level.
  Future<ChapterPath> resolveChapterPath(String bookId, RecipeFile file) =>
      _resolveChapterPath(_db, bookId, file);

  Future<ChapterPath> _resolveChapterPath(
    DatabaseExecutor db,
    String bookId,
    RecipeFile file,
  ) async {
    String? current;
    for (var i = 0; i < file.originChapters.length; i++) {
      final level = file.originChapters[i];
      final match = _match(await _chapters(db, bookId, current), level.id, level.title);
      if (match == null) {
        return ChapterPath(current, [for (final c in file.originChapters.skip(i)) c.title]);
      }
      current = match;
    }
    return ChapterPath(current, const []);
  }

  /// The recipe in [chapterId] matching the file's recipe, if any.
  Future<String?> findDuplicateRecipe(String chapterId, RecipeFile file) async => _match(
    await _db.query(
      'recipes',
      where: 'chapter_id = ?',
      whereArgs: [chapterId],
      orderBy: 'position ASC, rowid ASC',
    ),
    file.id,
    file.title,
  );

  // ---------------------------------------------------------------- import

  /// Ids of every book, chapter and recipe in the library.
  Future<Set<String>> _usedIds(DatabaseExecutor db) async => {
    for (final table in ['books', 'chapters', 'recipes'])
      for (final r in await db.query(table, columns: ['id'])) r['id'] as String,
  };

  /// Keeps a file id unless the library already uses it (then a fresh one),
  /// so a later re-import of the same file can still match by id.
  lj.IdMapper _mapper(Set<String> used) => (fileId) {
    final id = fileId != null && fileId.isNotEmpty && !used.contains(fileId) ? fileId : lj.newId();
    used.add(id);
    return id;
  };

  Future<int> _nextPosition(
    DatabaseExecutor db,
    String table,
    String where,
    List<Object?> args,
  ) async {
    final r = await db.rawQuery('SELECT MAX(position) AS m FROM $table WHERE $where', args);
    return (r.first['m'] as int? ?? -1) + 1;
  }

  /// Adds the file's book at the end of the library, or in place of
  /// [replaceBookId] (same position; favourites of chapters and recipes that
  /// exist again afterwards are kept). Returns the imported book's id.
  Future<String> importBook(BookFile file, {String? replaceBookId}) async {
    await ingestZipImages(file._archive, _imageStore);
    final id = await _db.transaction((txn) async {
      var position = await _nextPosition(txn, 'books', '1 = 1', []);
      var favRecipes = <Map<String, Object?>>[];
      var favChapters = <Map<String, Object?>>[];
      if (replaceBookId != null) {
        position =
            (await txn.query(
                  'books',
                  where: 'id = ?',
                  whereArgs: [replaceBookId],
                )).single['position']
                as int;
        favRecipes = await txn.rawQuery(
          'SELECT f.* FROM favorite_recipes f JOIN recipes r ON r.id = f.recipe_id '
          'JOIN chapters c ON c.id = r.chapter_id WHERE c.book_id = ?',
          [replaceBookId],
        );
        favChapters = await txn.rawQuery(
          'SELECT f.* FROM favorite_chapters f JOIN chapters c ON c.id = f.chapter_id '
          'WHERE c.book_id = ?',
          [replaceBookId],
        );
        await txn.delete('books', where: 'id = ?', whereArgs: [replaceBookId]);
      }
      final bookId = await lj.insertBook(
        txn,
        file.book,
        position: position,
        ids: _mapper(await _usedIds(txn)),
      );
      for (final f in favRecipes) {
        if ((await txn.query('recipes', where: 'id = ?', whereArgs: [f['recipe_id']])).isNotEmpty) {
          await txn.insert('favorite_recipes', f);
        }
      }
      for (final f in favChapters) {
        if ((await txn.query(
          'chapters',
          where: 'id = ?',
          whereArgs: [f['chapter_id']],
        )).isNotEmpty) {
          await txn.insert('favorite_chapters', f);
        }
      }
      return bookId;
    });
    await _repo.rebuildFts();
    return id;
  }

  /// Puts the file's recipe in [chapterId] of [bookId] (at the end), or,
  /// without a chapter, in its origin chapter path in that book, creating the
  /// missing levels at the end of their parents. With [replaceRecipeId], that
  /// recipe takes the imported content instead, keeping its id, chapter,
  /// position and favourite. Returns the recipe's id and chapter.
  Future<({String recipeId, String chapterId})> importRecipe(
    RecipeFile file, {
    required String bookId,
    String? chapterId,
    String? replaceRecipeId,
  }) async {
    await ingestZipImages(file._archive, _imageStore);
    final result = await _db.transaction((txn) async {
      if (replaceRecipeId != null) {
        await txn.update(
          'recipes',
          lj.recipeContent(file.recipe),
          where: 'id = ?',
          whereArgs: [replaceRecipeId],
        );
        final row = (await txn.query(
          'recipes',
          where: 'id = ?',
          whereArgs: [replaceRecipeId],
        )).single;
        return (recipeId: replaceRecipeId, chapterId: row['chapter_id'] as String);
      }
      var target = chapterId;
      if (target == null) {
        final path = await _resolveChapterPath(txn, bookId, file);
        target = path.chapterId;
        for (final title in path.missing) {
          final id = lj.newId();
          await txn.insert('chapters', {
            'id': id,
            'book_id': bookId,
            'parent_chapter_id': target,
            'title': title,
            'presentation': '',
            'position': await _nextPosition(
              txn,
              'chapters',
              target == null
                  ? 'book_id = ? AND parent_chapter_id IS NULL'
                  : 'book_id = ? AND parent_chapter_id = ?',
              target == null ? [bookId] : [bookId, target],
            ),
          });
          target = id;
        }
      }
      final recipeId = await lj.insertRecipe(
        txn,
        file.recipe,
        chapterId: target!,
        position: await _nextPosition(txn, 'recipes', 'chapter_id = ?', [target]),
        ids: _mapper(await _usedIds(txn)),
      );
      return (recipeId: recipeId, chapterId: target);
    });
    await _repo.rebuildFts();
    return result;
  }
}
