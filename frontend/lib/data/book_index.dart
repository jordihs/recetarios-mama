import 'package:recetarios/data/models.dart';

enum BookIndexKind { chapter, recipe }

/// One line of a book's index: a chapter (any level) or a recipe.
class BookIndexEntry {
  const BookIndexEntry({
    required this.kind,
    required this.id,
    required this.chapterId,
    required this.title,
    required this.depth,
  });

  final BookIndexKind kind;
  final String id;

  /// For a chapter, its own id; for a recipe, the chapter holding it.
  final String chapterId;
  final String title;

  /// 0 for top-level chapters; a sub-chapter or recipe is one deeper than
  /// the chapter holding it.
  final int depth;

  bool get isChapter => kind == BookIndexKind.chapter;
}

/// The book's tree flattened in reading order: each chapter, then its
/// sub-chapters (recursively), then its own recipes. The same order the
/// screens list and the book PDF prints.
///
/// The listings are synchronous lookups, so the book page can pass the
/// values of the list providers it watches (empty while loading), and
/// [buildBookIndex] can pass a tree loaded beforehand.
List<BookIndexEntry> walkBookIndex({
  required List<ItemSummary> Function(String? parentId) chaptersOf,
  required List<ItemSummary> Function(String chapterId) recipesOf,
}) {
  final entries = <BookIndexEntry>[];

  void addChapter(ItemSummary chapter, int depth) {
    entries.add(BookIndexEntry(
      kind: BookIndexKind.chapter,
      id: chapter.id,
      chapterId: chapter.id,
      title: chapter.title,
      depth: depth,
    ));
    for (final sub in chaptersOf(chapter.id)) {
      addChapter(sub, depth + 1);
    }
    for (final recipe in recipesOf(chapter.id)) {
      entries.add(BookIndexEntry(
        kind: BookIndexKind.recipe,
        id: recipe.id,
        chapterId: chapter.id,
        title: recipe.title,
        depth: depth + 1,
      ));
    }
  }

  for (final chapter in chaptersOf(null)) {
    addChapter(chapter, 0);
  }
  return entries;
}

typedef ListChapters = Future<List<ItemSummary>> Function(String bookId, String? parentId);
typedef ListRecipes = Future<List<ItemSummary>> Function(String chapterId);

/// [walkBookIndex] over listings that must be awaited (the repository):
/// loads every chapter and recipe list of the book first, then walks them.
Future<List<BookIndexEntry>> buildBookIndex(
  String bookId, {
  required ListChapters listChapters,
  required ListRecipes listRecipes,
}) async {
  final chapters = <String?, List<ItemSummary>>{};
  final recipes = <String, List<ItemSummary>>{};

  Future<void> load(String? parentId) async {
    final list = chapters[parentId] = await listChapters(bookId, parentId);
    for (final chapter in list) {
      recipes[chapter.id] = await listRecipes(chapter.id);
      await load(chapter.id);
    }
  }

  await load(null);
  return walkBookIndex(
    chaptersOf: (parentId) => chapters[parentId] ?? const [],
    recipesOf: (chapterId) => recipes[chapterId] ?? const [],
  );
}
