import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:recetarios/app/providers.dart';
import 'package:recetarios/data/book_index.dart';
import 'package:recetarios/data/chapters_repository.dart';
import 'package:recetarios/data/local/image_store.dart';
import 'package:recetarios/data/models.dart';
import 'package:recetarios/features/books/book_list_screen.dart';
import 'package:recetarios/features/books/export_book_pdf.dart';
import 'package:recetarios/features/recipes/recipe_list_section.dart';
import 'package:recetarios/features/transfer/item_transfer_flow.dart';
import 'package:recetarios/l10n/app_localizations.dart';
import 'package:recetarios/widgets/favorite_toggle.dart';
import 'package:recetarios/widgets/item_card.dart';
import 'package:recetarios/widgets/markdown_view.dart';

final chaptersRepositoryProvider = Provider<ChaptersRepository>(
  (ref) => ChaptersRepository(ref.watch(repositoryProvider)),
);

final chapterListProvider =
    FutureProvider.family<List<ItemSummary>, ({String bookId, String? parentId})>(
  (ref, args) =>
      ref.watch(chaptersRepositoryProvider).list(args.bookId, parentChapterId: args.parentId),
);

final chapterDetailProvider = FutureProvider.family<ChapterDetail, String>(
  (ref, id) => ref.watch(chaptersRepositoryProvider).get(id),
);
class ChapterListScreen extends ConsumerWidget {
  const ChapterListScreen({super.key, required this.bookId, this.chapterId, this.recipesSection});

  final String bookId;
  final String? chapterId;
  final Widget? recipesSection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final chapters = ref.watch(chapterListProvider((bookId: bookId, parentId: chapterId)));

    final String parentTitle;
    final String parentPresentation;
    final String? parentNote;
    final String editRoute;
    final String editTooltip;
    if (chapterId == null) {
      final book = ref.watch(bookDetailProvider(bookId));
      parentTitle = book.value?.title ?? '';
      parentPresentation = book.value?.presentation ?? '';
      parentNote = book.value?.note;
      editRoute = '/books/$bookId/edit';
      editTooltip = l10n.editBook;
    } else {
      final chapter = ref.watch(chapterDetailProvider(chapterId!));
      parentTitle = chapter.value?.title ?? '';
      parentPresentation = chapter.value?.presentation ?? '';
      parentNote = chapter.value?.note;
      editRoute = '/books/$bookId/chapters/$chapterId/edit';
      editTooltip = l10n.editChapter;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(parentTitle),
        actions: [
          if (chapterId != null) FavoriteToggle(id: chapterId!, kind: FavoriteKind.chapter),
          if (chapterId == null) _ExportBookButton(bookId: bookId),
          if (chapterId == null)
            IconButton(
              tooltip: l10n.exportBookFile,
              icon: const Icon(Icons.ios_share),
              onPressed: () => exportBookFileFlow(context, ref, bookId, parentTitle),
            ),
          IconButton(
            tooltip: editTooltip,
            icon: const Icon(Icons.edit),
            onPressed: () => context.push(editRoute),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          final query = chapterId == null ? '' : '?parent=$chapterId';
          context.push('/books/$bookId/chapters/new$query');
        },
        icon: const Icon(Icons.add),
        label: Text(l10n.addChapter),
      ),
      body: chapters.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('$error')),
        data: (items) {
          final imageStore = ref.watch(imageStoreProvider);
          return CustomScrollView(
            slivers: [
              if (parentPresentation.isNotEmpty || (parentNote?.isNotEmpty ?? false))
                SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 860),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (parentPresentation.isNotEmpty)
                              MarkdownView(
                                  markdown: parentPresentation,
                                  imageStore: imageStore),
                            if (parentNote != null && parentNote.isNotEmpty)
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(l10n.note,
                                          style: Theme.of(context).textTheme.titleSmall),
                                      const SizedBox(height: 4),
                                      Text(parentNote),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (chapterId == null) SliverToBoxAdapter(child: _BookIndex(bookId: bookId)),
              if (items.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Text(
                      chapterId == null ? l10n.chapters : l10n.subchapters,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: _ChapterGrid(
                      items: items,
                      bookId: bookId,
                      parentId: chapterId,
                      imageStore: imageStore),
                ),
              ] else if (recipesSection == null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                        child: Text(l10n.noChapters, textAlign: TextAlign.center)),
                  ),
                ),
              if (recipesSection != null) SliverToBoxAdapter(child: recipesSection),
            ],
          );
        },
      ),
    );
  }
}

/// The book page's "Índice": every chapter, sub-chapter and recipe, indented
/// by level and linked to its page. Starts collapsed to the top-level
/// chapters; the expanded set lives in this state, so it survives visiting a
/// chapter or recipe and resets when the book is opened again.
class _BookIndex extends ConsumerStatefulWidget {
  const _BookIndex({required this.bookId});

  final String bookId;

  @override
  ConsumerState<_BookIndex> createState() => _BookIndexState();
}

class _BookIndexState extends ConsumerState<_BookIndex> {
  final _expanded = <String>{};

  @override
  Widget build(BuildContext context) {
    // Watches the same list providers the screens use (rather than a
    // provider built on them), so every edit flow that refreshes those lists
    // refreshes the index too; lists still loading count as empty for now.
    final entries = walkBookIndex(
      chaptersOf: (parentId) =>
          ref.watch(chapterListProvider((bookId: widget.bookId, parentId: parentId))).value ??
          const [],
      recipesOf: (chapterId) => ref.watch(recipeListProvider(chapterId)).value ?? const [],
    );
    if (entries.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    final rows = <Widget>[];
    // Chapters above the current entry, one per depth.
    final path = <BookIndexEntry>[];
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      path.length = entry.depth.clamp(0, path.length);
      final visible = path.every((chapter) => _expanded.contains(chapter.id));
      if (entry.isChapter) path.add(entry);
      if (!visible) continue;

      final hasContents =
          entry.isChapter && i + 1 < entries.length && entries[i + 1].depth > entry.depth;
      final expanded = _expanded.contains(entry.id);
      rows.add(Padding(
        padding: EdgeInsets.only(left: 20.0 * entry.depth),
        child: Row(
          children: [
            Icon(entry.isChapter ? Icons.menu_book : Icons.restaurant,
                size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: InkWell(
                onTap: () => context.push(entry.isChapter
                    ? '/books/${widget.bookId}/chapters/${entry.id}'
                    : '/books/${widget.bookId}/chapters/${entry.chapterId}/recipes/${entry.id}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    entry.title,
                    style: entry.isChapter ? theme.textTheme.titleSmall : theme.textTheme.bodyMedium,
                  ),
                ),
              ),
            ),
            if (hasContents)
              IconButton(
                tooltip: expanded ? l10n.collapse : l10n.expand,
                icon: Icon(expanded ? Icons.expand_less : Icons.expand_more),
                onPressed: () => setState(() {
                  if (!_expanded.remove(entry.id)) _expanded.add(entry.id);
                }),
              ),
          ],
        ),
      ));
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            key: const Key('book-index'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.bookIndex, style: theme.textTheme.titleMedium),
              const SizedBox(height: 4),
              ...rows,
            ],
          ),
        ),
      ),
    );
  }
}

/// Exports the book to PDF from its page. Disabled, showing a spinner, while
/// an export runs, so a second tap can't start a second export.
class _ExportBookButton extends ConsumerStatefulWidget {
  const _ExportBookButton({required this.bookId});

  final String bookId;

  @override
  ConsumerState<_ExportBookButton> createState() => _ExportBookButtonState();
}

class _ExportBookButtonState extends ConsumerState<_ExportBookButton> {
  bool _busy = false;

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      await exportBookPdfFlow(context, ref, widget.bookId);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: AppLocalizations.of(context)!.exportBookPdf,
      icon: _busy
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.print),
      onPressed: _busy ? null : _export,
    );
  }
}

class _ChapterGrid extends ConsumerWidget {
  const _ChapterGrid({
    required this.items,
    required this.bookId,
    this.parentId,
    required this.imageStore,
  });

  final List<ItemSummary> items;
  final String bookId;
  final String? parentId;
  final ImageStore imageStore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(builder: (context, constraints) {
      final columns = (constraints.maxWidth / 280).floor().clamp(1, 6);
      return GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        crossAxisCount: columns,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.95,
        children: [
          for (var i = 0; i < items.length; i++)
            ItemCard(
              title: items[i].title,
              description: items[i].description,
              imageFilePath: items[i].image == null
                  ? null
                  : imageStore.pathFor(items[i].image!),
              onTap: () => context.push('/books/$bookId/chapters/${items[i].id}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FavoriteToggle(id: items[i].id, kind: FavoriteKind.chapter),
                  _ChapterMenu(
                      item: items[i], index: i, items: items, bookId: bookId, parentId: parentId),
                ],
              ),
            ),
        ],
      );
    });
  }
}

class _ChapterMenu extends ConsumerWidget {
  const _ChapterMenu({
    required this.item,
    required this.index,
    required this.items,
    required this.bookId,
    this.parentId,
  });

  final ItemSummary item;
  final int index;
  final List<ItemSummary> items;
  final String bookId;
  final String? parentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    return MenuAnchor(
      builder: (context, controller, _) => IconButton(
        tooltip: MaterialLocalizations.of(context).showMenuTooltip,
        icon: const Icon(Icons.more_vert),
        onPressed: () => controller.isOpen ? controller.close() : controller.open(),
      ),
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.edit),
          onPressed: () => context.push('/books/$bookId/chapters/${item.id}/edit'),
          child: Text(l10n.editChapter),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.arrow_upward),
          onPressed: index == 0 ? null : () => _move(ref, -1),
          child: Text(l10n.moveUp),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.arrow_downward),
          onPressed: index == items.length - 1 ? null : () => _move(ref, 1),
          child: Text(l10n.moveDown),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.delete),
          onPressed: () => _confirmDelete(context, ref),
          child: Text(l10n.deleteChapter),
        ),
      ],
    );
  }

  Future<void> _move(WidgetRef ref, int delta) async {
    final ids = items.map((e) => e.id).toList();
    final target = index + delta;
    ids[index] = ids[target];
    ids[target] = item.id;
    await ref.read(chaptersRepositoryProvider).reorder(bookId, parentId, ids);
    ref.invalidate(chapterListProvider((bookId: bookId, parentId: parentId)));
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.deleteChapter),
        content: Text(l10n.deleteChapterConfirm(item.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(chaptersRepositoryProvider).delete(item.id);
      ref.invalidate(chapterListProvider((bookId: bookId, parentId: parentId)));
    }
  }
}
