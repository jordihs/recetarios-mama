import 'package:flutter/material.dart';

import 'package:recetarios/data/local/item_file_service.dart';
import 'package:recetarios/data/models.dart';
import 'package:recetarios/l10n/app_localizations.dart';

/// Where to import a recipe: a book and, optionally, one of its chapters
/// (null: the recipe's original chapter path in that book).
typedef ImportRecipeChoice = ({String bookId, String? chapterId});

/// A chapter offered as a destination, with its path for display.
typedef ChapterOption = ({String id, String path});

/// Asks where to put an imported recipe. The book is required; it is
/// preselected when the library has the recipe's original book. The chapter
/// defaults to the recipe's original one (matched in the chosen book, or to
/// be created), or can be any chapter of the book.
class ImportRecipeDialog extends StatefulWidget {
  const ImportRecipeDialog({
    super.key,
    required this.recipeTitle,
    required this.originChapters,
    required this.books,
    required this.initialBookId,
    required this.chaptersOf,
    required this.originIn,
  });

  static const bookFieldKey = Key('import-recipe-book');
  static const chapterFieldKey = Key('import-recipe-chapter');

  final String recipeTitle;

  /// Titles of the recipe's original chapter path, top level first.
  final List<String> originChapters;
  final List<ItemSummary> books;
  final String? initialBookId;
  final Future<List<ChapterOption>> Function(String bookId) chaptersOf;
  final Future<ChapterPath> Function(String bookId) originIn;

  @override
  State<ImportRecipeDialog> createState() => _ImportRecipeDialogState();
}

class _ImportRecipeDialogState extends State<ImportRecipeDialog> {
  String? _bookId;
  String? _chapterId; // null: the original chapter
  List<ChapterOption> _chapters = const [];
  ChapterPath? _origin;

  @override
  void initState() {
    super.initState();
    if (widget.initialBookId != null) _selectBook(widget.initialBookId!);
  }

  Future<void> _selectBook(String bookId) async {
    setState(() {
      _bookId = bookId;
      _chapterId = null;
      _chapters = const [];
      _origin = null;
    });
    final chapters = await widget.chaptersOf(bookId);
    final origin = await widget.originIn(bookId);
    if (!mounted || _bookId != bookId) return;
    setState(() {
      _chapters = chapters;
      _origin = origin;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    var original = l10n.originalChapter(widget.originChapters.join(' › '));
    if (_origin != null && _origin!.missing.isNotEmpty) original += ' ${l10n.willBeCreated}';

    return AlertDialog(
      title: Text(l10n.importRecipeTitle(widget.recipeTitle)),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              key: ImportRecipeDialog.bookFieldKey,
              initialValue: _bookId,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.book),
              items: [
                for (final b in widget.books)
                  DropdownMenuItem(
                    value: b.id,
                    child: Text(b.title, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (id) {
                if (id != null) _selectBook(id);
              },
            ),
            const SizedBox(height: 16),
            KeyedSubtree(
              key: ImportRecipeDialog.chapterFieldKey,
              child: DropdownButtonFormField<String?>(
                // Rebuilt per book, so the selection resets with it.
                key: ValueKey(('chapter', _bookId, _chapters.length)),
                initialValue: _chapterId,
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.chapter),
                items: _bookId == null
                    ? const []
                    : [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(original, overflow: TextOverflow.ellipsis),
                        ),
                        for (final c in _chapters)
                          DropdownMenuItem<String?>(
                            value: c.id,
                            child: Text(c.path, overflow: TextOverflow.ellipsis),
                          ),
                      ],
                onChanged: _bookId == null ? null : (id) => setState(() => _chapterId = id),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.cancel)),
        FilledButton(
          onPressed: _bookId == null
              ? null
              : () => Navigator.of(
                  context,
                ).pop<ImportRecipeChoice>((bookId: _bookId!, chapterId: _chapterId)),
          child: Text(l10n.importAction),
        ),
      ],
    );
  }
}
