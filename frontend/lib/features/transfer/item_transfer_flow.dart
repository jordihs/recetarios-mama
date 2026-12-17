// Export and import of single books (.libro) and recipes (.receta)
// (openspec/specs/book-recipe-exchange). The data work and the matching
// against the library are in ItemFileService; these flows pick files and ask
// the user.

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:recetarios/app/platform_services.dart';
import 'package:recetarios/app/providers.dart';
import 'package:recetarios/data/book_index.dart';
import 'package:recetarios/data/local/archive_service.dart';
import 'package:recetarios/features/books/book_list_screen.dart';
import 'package:recetarios/features/chapters/chapter_list_screen.dart';
import 'package:recetarios/features/recipes/recipe_list_section.dart';
import 'package:recetarios/features/recipes/recipe_view_screen.dart';
import 'package:recetarios/features/transfer/import_progress.dart';
import 'package:recetarios/features/transfer/import_recipe_dialog.dart';
import 'package:recetarios/l10n/app_localizations.dart';

const _bookType = XTypeGroup(label: 'Libro', extensions: ['libro']);
const _recipeType = XTypeGroup(label: 'Receta', extensions: ['receta']);

/// [title] as a file name with [extension], without characters Windows
/// rejects.
String _fileName(String title, String extension) {
  final name = title.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '_').trim();
  return '${name.isEmpty ? extension : name}.$extension';
}

void _snack(BuildContext context, String text) {
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

Future<void> _error(BuildContext context, Object error) async {
  if (!context.mounted) return;
  final l10n = AppLocalizations.of(context)!;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.errorTitle),
      content: Text(switch (error) {
        ArchiveException() => error.message,
        DocumentsUnwritableException() => l10n.documentsUnwritable,
        _ => '$error',
      }),
      actions: [
        FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.accept)),
      ],
    ),
  );
}

/// Refreshes every list and detail an import can change.
void _refreshAfterImport(WidgetRef ref) {
  ref.invalidate(bookListProvider);
  ref.invalidate(bookDetailProvider);
  ref.invalidate(chapterListProvider);
  ref.invalidate(chapterDetailProvider);
  ref.invalidate(recipeListProvider);
  ref.invalidate(recipeDetailProvider);
  ref.invalidate(favoriteRecipesProvider);
  ref.invalidate(favoriteRecipeIdsProvider);
  ref.invalidate(favoriteChaptersProvider);
  ref.invalidate(favoriteChapterIdsProvider);
}

/// "Reemplazar" (true), "Conservar ambos" (false) or "Cancelar" (null).
Future<bool?> _replaceOrKeep(BuildContext context, String question) {
  final l10n = AppLocalizations.of(context)!;
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(question),
      content: Text(l10n.replaceOrKeepBody),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancel)),
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.keepBoth)),
        FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(l10n.replace)),
      ],
    ),
  );
}

Future<void> exportBookFileFlow(
  BuildContext context,
  WidgetRef ref,
  String bookId,
  String title,
) async {
  final l10n = AppLocalizations.of(context)!;
  try {
    final saved = await PlatformServices.instance.saveExport(
      _fileName(title, 'libro'),
      const [_bookType],
      (path) => ref.read(itemFileServiceProvider).exportBook(bookId, path),
    );
    if (saved != null && context.mounted) _snack(context, l10n.bookFileExported(saved));
  } catch (e) {
    if (context.mounted) await _error(context, e);
  }
}

Future<void> exportRecipeFileFlow(
  BuildContext context,
  WidgetRef ref,
  String recipeId,
  String title,
) async {
  final l10n = AppLocalizations.of(context)!;
  try {
    final saved = await PlatformServices.instance.saveExport(
      _fileName(title, 'receta'),
      const [_recipeType],
      (path) => ref.read(itemFileServiceProvider).exportRecipe(recipeId, path),
    );
    if (saved != null && context.mounted) _snack(context, l10n.recipeFileExported(saved));
  } catch (e) {
    if (context.mounted) await _error(context, e);
  }
}

/// Picks a file of [type] as a local copy (see [PlatformServices.pickFilePath])
/// and runs [use] on its path, deleting the copy afterwards.
Future<void> _withPickedFile(XTypeGroup type, Future<void> Function(String path) use) async {
  final platform = PlatformServices.instance;
  final path = await platform.pickFilePath([type]);
  if (path == null) return;
  try {
    await use(path);
  } finally {
    await platform.deletePickedCopy(path);
  }
}

Future<void> importBookFileFlow(BuildContext context, WidgetRef ref) =>
    _withPickedFile(_bookType, (path) => importBookFromPath(context, ref, path));

/// The part of [importBookFileFlow] after the file is picked. Also used for
/// files opened from the OS.
Future<void> importBookFromPath(BuildContext context, WidgetRef ref, String path) async {
  if (!context.mounted) return;
  final l10n = AppLocalizations.of(context)!;
  final files = ref.read(itemFileServiceProvider);
  try {
    final (file, existing) = await showImportProgress(context, l10n.importingBook, () async {
      final file = await files.readBookFile(path);
      return (file, await files.findBook(file));
    });
    String? replace;
    if (existing != null) {
      if (!context.mounted) return;
      final choice = await _replaceOrKeep(context, l10n.bookAlreadyThere(file.title));
      if (choice == null) return;
      if (choice) replace = existing;
    }
    if (!context.mounted) return;
    await showImportProgress(
      context,
      l10n.importingBook,
      () => files.importBook(file, replaceBookId: replace),
    );
    _refreshAfterImport(ref);
    if (context.mounted) _snack(context, l10n.bookFileImported);
  } catch (e) {
    if (context.mounted) await _error(context, e);
  }
}

/// Every chapter of [bookId] with its path ("Arroces › Paellas"), in
/// reading order.
Future<List<ChapterOption>> _chapterOptions(WidgetRef ref, String bookId) async {
  final repo = ref.read(repositoryProvider);
  final entries = await buildBookIndex(
    bookId,
    listChapters: (bookId, parentId) => repo.listChapters(bookId, parentChapterId: parentId),
    listRecipes: (_) async => const [],
  );
  final path = <String>[];
  return [
    for (final e in entries)
      if (e.isChapter)
        () {
          path
            ..length = e.depth
            ..add(e.title);
          return (id: e.id, path: path.join(' › '));
        }(),
  ];
}

Future<void> importRecipeFileFlow(BuildContext context, WidgetRef ref) =>
    _withPickedFile(_recipeType, (path) async {
      if (context.mounted) await importRecipeFromPath(context, ref, path);
    });

/// The part of [importRecipeFileFlow] after the file is picked. Also used
/// for files opened from the OS.
Future<void> importRecipeFromPath(BuildContext context, WidgetRef ref, String path) async {
  final l10n = AppLocalizations.of(context)!;
  final files = ref.read(itemFileServiceProvider);
  try {
    final file = await files.readRecipeFile(path);
    final books = await ref.read(repositoryProvider).listBooks();
    final initialBook = await files.findRecipeBook(file);
    if (!context.mounted) return;
    final choice = await showDialog<ImportRecipeChoice>(
      context: context,
      builder: (_) => ImportRecipeDialog(
        recipeTitle: file.title,
        originChapters: [for (final c in file.originChapters) c.title],
        books: books,
        initialBookId: initialBook,
        chaptersOf: (bookId) => _chapterOptions(ref, bookId),
        originIn: (bookId) => files.resolveChapterPath(bookId, file),
      ),
    );
    if (choice == null) return;

    // The destination chapter, if it exists already, may hold the recipe; a
    // chapter this import creates can't.
    final origin = await files.resolveChapterPath(choice.bookId, file);
    final destination = choice.chapterId ?? (origin.missing.isEmpty ? origin.chapterId : null);
    String? replace;
    if (destination != null) {
      final duplicate = await files.findDuplicateRecipe(destination, file);
      if (duplicate != null) {
        if (!context.mounted) return;
        final keep = await _replaceOrKeep(context, l10n.recipeAlreadyThere(file.title));
        if (keep == null) return;
        if (keep) replace = duplicate;
      }
    }

    final result = await files.importRecipe(
      file,
      bookId: choice.bookId,
      chapterId: choice.chapterId,
      replaceRecipeId: replace,
    );
    _refreshAfterImport(ref);
    final book = books.firstWhere((b) => b.id == choice.bookId).title;
    final chapter = (await _chapterOptions(
      ref,
      choice.bookId,
    )).firstWhere((c) => c.id == result.chapterId).path;
    if (context.mounted) _snack(context, l10n.recipeFileImported('$book › $chapter'));
  } catch (e) {
    if (context.mounted) await _error(context, e);
  }
}
