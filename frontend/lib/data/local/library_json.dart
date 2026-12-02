// Serialisation of books, chapters and recipes to and from JSON maps, shared
// by the whole-library archive (.recetarios) and the single book (.libro) and
// recipe (.receta) files, so the three formats can't drift apart.
import 'dart:convert';
import 'dart:math';

import 'package:sqflite/sqflite.dart';

/// Maps an item's id from a file to the id it gets in the library. Given
/// null (items from old archives without ids) it must return a fresh id.
typedef IdMapper = String Function(String? fileId);

/// Keeps the file's id, or makes one for items without.
String keepId(String? fileId) => fileId ?? newId();

// ---------------------------------------------------------------- export

/// A book row with its chapters (recursively) and recipes, as a map.
Future<Map<String, dynamic>> exportBook(DatabaseExecutor db, Map<String, Object?> book) async {
  final bookId = book['id'] as String;
  return {
    'id': bookId,
    'title': book['title'],
    'cover_image': book['cover_image'],
    'presentation': book['presentation'],
    'note': book['note'],
    'position': book['position'],
    'chapters': await exportChapters(db, bookId, null),
  };
}

/// The chapters under [parentId] (top level when null), each with its
/// sub-chapters and recipes, in order.
Future<List<Map<String, dynamic>>> exportChapters(
  DatabaseExecutor db,
  String bookId,
  String? parentId,
) async {
  final where = parentId == null
      ? 'book_id = ? AND parent_chapter_id IS NULL'
      : 'book_id = ? AND parent_chapter_id = ?';
  final args = parentId == null ? [bookId] : [bookId, parentId];
  final rows = await db.query('chapters', where: where, whereArgs: args, orderBy: 'position ASC');
  final result = <Map<String, dynamic>>[];
  for (final ch in rows) {
    final chId = ch['id'] as String;
    final subchapters = await exportChapters(db, bookId, chId);
    final recipes = await db.query(
      'recipes',
      where: 'chapter_id = ?',
      whereArgs: [chId],
      orderBy: 'position ASC',
    );
    result.add({
      'id': chId,
      'book_id': ch['book_id'],
      'parent_chapter_id': ch['parent_chapter_id'],
      'title': ch['title'],
      'cover_image': ch['cover_image'],
      'presentation': ch['presentation'],
      'note': ch['note'],
      'position': ch['position'],
      'chapters': subchapters,
      'recipes': recipes.map(exportRecipe).toList(),
    });
  }
  return result;
}

/// A recipe row as a map.
Map<String, dynamic> exportRecipe(Map<String, Object?> r) => {
  'id': r['id'],
  'chapter_id': r['chapter_id'],
  'title': r['title'],
  'image': r['image'],
  'introduction': r['introduction'],
  'ingredients': r['ingredients'],
  'preparation': r['preparation'],
  'note': r['note'],
  'position': r['position'],
};

/// Hashes of every image an exported book map references (covers, recipe
/// photos and inline `image://` images).
Set<String> bookImageHashes(Map<String, dynamic> book) {
  final hashes = <String>{};
  _addHash(hashes, book['cover_image']);
  for (final ch in (book['chapters'] as List? ?? [])) {
    _chapterHashes(hashes, (ch as Map).cast<String, dynamic>());
  }
  return hashes;
}

/// Hashes of every image an exported recipe map references.
Set<String> recipeImageHashes(Map<String, dynamic> recipe) {
  final hashes = <String>{};
  _recipeHashes(hashes, recipe);
  return hashes;
}

void _addHash(Set<String> hashes, dynamic value) {
  if (value is String && value.isNotEmpty) hashes.add(value);
}

void _markdownHashes(Set<String> hashes, dynamic field) {
  if (field is! String) return;
  for (final m in RegExp(r'image://([0-9a-f]{64})').allMatches(field)) {
    hashes.add(m.group(1)!);
  }
}

void _recipeHashes(Set<String> hashes, Map<String, dynamic> r) {
  _addHash(hashes, r['image']);
  _markdownHashes(hashes, r['introduction']);
  _markdownHashes(hashes, r['preparation']);
  _markdownHashes(hashes, r['note']);
}

void _chapterHashes(Set<String> hashes, Map<String, dynamic> ch) {
  _addHash(hashes, ch['cover_image']);
  for (final r in (ch['recipes'] as List? ?? [])) {
    _recipeHashes(hashes, (r as Map).cast<String, dynamic>());
  }
  for (final sub in (ch['chapters'] as List? ?? [])) {
    _chapterHashes(hashes, (sub as Map).cast<String, dynamic>());
  }
}

// ---------------------------------------------------------------- import

/// Inserts a book map with its chapters and recipes; returns the book's id.
///
/// With the default [ids] (keep the file's ids) chapters and recipes also
/// honour the parent ids written in the file, as whole-library archives
/// from older versions need. With a custom mapper, the tree structure alone
/// decides parents, so remapped ids stay consistent.
Future<String> insertBook(
  DatabaseExecutor db,
  Map<String, dynamic> book, {
  required int position,
  IdMapper? ids,
}) async {
  final bookId = (ids ?? keepId)(book['id'] as String?);
  await db.insert('books', {
    'id': bookId,
    'title': book['title'] ?? '',
    'cover_image': nullableImage(book['cover_image']),
    'presentation': book['presentation'] ?? '',
    'note': book['note'],
    'position': position,
  }, conflictAlgorithm: ConflictAlgorithm.replace);
  await insertChapters(db, (book['chapters'] as List?) ?? [], bookId: bookId, ids: ids);
  return bookId;
}

/// Inserts chapter maps (with their sub-chapters and recipes) under
/// [parentChapterId], or at the top level of the book when null.
Future<void> insertChapters(
  DatabaseExecutor db,
  List chapters, {
  required String bookId,
  String? parentChapterId,
  IdMapper? ids,
}) async {
  for (int i = 0; i < chapters.length; i++) {
    final ch = (chapters[i] as Map).cast<String, dynamic>();
    final chId = (ids ?? keepId)(ch['id'] as String?);
    await db.insert('chapters', {
      'id': chId,
      'book_id': ids == null ? (ch['book_id'] as String?) ?? bookId : bookId,
      'parent_chapter_id': ids == null
          ? (ch['parent_chapter_id'] as String?) ?? parentChapterId
          : parentChapterId,
      'title': ch['title'] ?? '',
      'cover_image': nullableImage(ch['cover_image']),
      'presentation': ch['presentation'] ?? '',
      'note': ch['note'],
      'position': ch['position'] ?? i,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    // Accept both 'chapters' (Dart format) and 'children' (legacy Python format).
    final subchapters = (ch['chapters'] as List?) ?? (ch['children'] as List?) ?? [];
    await insertChapters(db, subchapters, bookId: bookId, parentChapterId: chId, ids: ids);
    final recipes = ch['recipes'] as List? ?? [];
    for (int j = 0; j < recipes.length; j++) {
      final rec = (recipes[j] as Map).cast<String, dynamic>();
      await insertRecipe(
        db,
        rec,
        chapterId: ids == null ? (rec['chapter_id'] as String?) ?? chId : chId,
        position: rec['position'] as int? ?? j,
        ids: ids,
      );
    }
  }
}

/// Inserts one recipe map into [chapterId] at [position]; returns its id.
Future<String> insertRecipe(
  DatabaseExecutor db,
  Map<String, dynamic> rec, {
  required String chapterId,
  required int position,
  IdMapper? ids,
}) async {
  final id = (ids ?? keepId)(rec['id'] as String?);
  await db.insert('recipes', {
    'id': id,
    'chapter_id': chapterId,
    ...recipeContent(rec),
    'position': position,
  }, conflictAlgorithm: ConflictAlgorithm.replace);
  return id;
}

/// A recipe map's content columns (everything but id, chapter and position).
Map<String, Object?> recipeContent(Map<String, dynamic> rec) => {
  'title': rec['title'] ?? '',
  'image': nullableImage(rec['image']),
  'introduction': rec['introduction'] ?? '',
  'ingredients': parseIngredients(rec['ingredients']),
  'preparation': rec['preparation'] ?? '',
  'note': rec['note'],
};

/// A nullable image field, treating the Python string 'None' as null.
String? nullableImage(dynamic value) {
  if (value == null || value == 'None') return null;
  return value as String;
}

const _emptyIngredients = '{"servings":null,"groups":[]}';

/// A valid JSON ingredients string. Falls back to an empty structure when
/// the stored value is the old Python repr (e.g. "{'servings': None, ...}").
String parseIngredients(dynamic value) {
  if (value == null) return _emptyIngredients;
  if (value is String) {
    try {
      jsonDecode(value);
      return value;
    } catch (_) {
      return _emptyIngredients;
    }
  }
  return jsonEncode(value);
}

final _rng = Random.secure();

/// A random UUID v4 (no external package needed).
String newId() {
  final b = List<int>.generate(16, (_) => _rng.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String h(int v) => v.toRadixString(16).padLeft(2, '0');
  return '${h(b[0])}${h(b[1])}${h(b[2])}${h(b[3])}-'
      '${h(b[4])}${h(b[5])}-${h(b[6])}${h(b[7])}-'
      '${h(b[8])}${h(b[9])}-${h(b[10])}${h(b[11])}${h(b[12])}${h(b[13])}${h(b[14])}${h(b[15])}';
}
