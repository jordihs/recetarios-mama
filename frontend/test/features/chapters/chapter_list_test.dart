import 'dart:async';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:recetarios/app/platform_services.dart';
import 'package:recetarios/app/providers.dart';
import 'package:recetarios/data/local/pdf_service.dart';
import 'package:recetarios/data/models.dart';
import 'package:recetarios/features/books/book_list_screen.dart';
import 'package:recetarios/features/chapters/chapter_list_screen.dart';
import 'package:recetarios/features/recipes/recipe_list_section.dart';
import 'package:recetarios/l10n/app_localizations.dart';
import 'package:recetarios/widgets/item_card.dart';

import '../../helpers/test_database.dart';

Future<Widget> _wrap(
  Widget child, {
  required Map<String?, List<ItemSummary>> chaptersByParent,
  String bookPresentation = '',
  String chapterPresentation = '',
  PdfService? pdfService,
  Map<String, List<ItemSummary>> recipesByChapter = const {},
}) async {
  final imageStore = await testImageStore();
  return ProviderScope(
    overrides: [
      imageStoreProvider.overrideWithValue(imageStore),
      if (pdfService != null) pdfServiceProvider.overrideWithValue(pdfService),
      recipeListProvider.overrideWith(
        (ref, chapterId) async => recipesByChapter[chapterId] ?? <ItemSummary>[],
      ),
      favoriteRecipeIdsProvider.overrideWith((ref) async => <String>{}),
      favoriteChapterIdsProvider.overrideWith((ref) async => <String>{}),
      chapterListProvider.overrideWith(
        (ref, args) async => chaptersByParent[args.parentId] ?? <ItemSummary>[],
      ),
      bookDetailProvider.overrideWith(
        (ref, id) async => BookDetail(
          id: id,
          title: 'Libro $id',
          presentation: bookPresentation,
        ),
      ),
      chapterDetailProvider.overrideWith(
        (ref, id) async => ChapterDetail(
          id: id,
          bookId: 'book-1',
          title: 'Capítulo $id',
          presentation: chapterPresentation,
        ),
      ),
    ],
    child: MaterialApp(
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    ),
  );
}

/// A PDF service whose book exports finish (or fail) only when the test says.
class _FakePdfService implements PdfService {
  final calls = <String>[];
  final pending = <Completer<String>>[];

  @override
  Future<String> buildBookPdf(String bookId, {String? outputDir}) {
    calls.add(bookId);
    final completer = Completer<String>();
    pending.add(completer);
    return completer.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records what the app asks the OS to open, instead of opening it.
class _FakePlatform implements PlatformServices {
  final opened = <String>[];

  @override
  Future<void> openInOs(String path) async => opened.add(path);

  @override
  Stream<void> get openedFiles => const Stream.empty();

  @override
  Future<List<String>> takeOpenedFiles() async => const [];

  @override
  Future<String> localCopyOfOpened(String item) async => item;

  @override
  Future<Uint8List?> pickFileBytes(List<XTypeGroup> types) async => null;

  @override
  Future<String?> pickFilePath(List<XTypeGroup> types) async => null;

  @override
  Future<void> deletePickedCopy(String path) async {}

  /// Names suggested to the save dialog (which is always cancelled).
  final suggestedNames = <String>[];

  @override
  Future<String?> saveExport(
    String suggestedName,
    List<XTypeGroup> types,
    Future<void> Function(String path) write,
  ) async {
    suggestedNames.add(suggestedName);
    return null;
  }

  @override
  Future<String?> pickDirectory() async => null;
}

const _exportTooltip = 'Exportar libro a PDF';

IconButton _exportButton(WidgetTester tester) => tester.widget<IconButton>(
      find.ancestor(of: find.byTooltip(_exportTooltip), matching: find.byType(IconButton)),
    );

void main() {
  late _FakePlatform platform;
  setUp(() => PlatformServices.instance = platform = _FakePlatform());
  tearDown(PlatformServices.reset);

  testWidgets('pdf-export: Export from the book page', (tester) async {
    final pdf = _FakePdfService();
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1'),
      chaptersByParent: const {},
      pdfService: pdf,
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(_exportTooltip));
    await tester.pump();
    expect(pdf.calls, ['book-1']);
    pdf.pending.single.complete('/pdfs/Libro book-1.pdf');
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('PDF guardado en'), findsOneWidget);
    expect(platform.opened, ['/pdfs/Libro book-1.pdf']);
  });

  testWidgets('pdf-export: Export in progress', (tester) async {
    final pdf = _FakePdfService();
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1'),
      chaptersByParent: const {},
      pdfService: pdf,
    ));
    await tester.pumpAndSettle();
    expect(_exportButton(tester).onPressed, isNotNull);

    await tester.tap(find.byTooltip(_exportTooltip));
    await tester.pump();
    expect(_exportButton(tester).onPressed, isNull);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byTooltip(_exportTooltip), warnIfMissed: false);
    await tester.pump();
    expect(pdf.calls, hasLength(1));

    pdf.pending.single.complete('/pdfs/Libro.pdf');
    await tester.pump();
    await tester.pump();
    expect(_exportButton(tester).onPressed, isNotNull);
  });

  testWidgets('pdf-export: Export fails from the book page', (tester) async {
    final pdf = _FakePdfService();
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1'),
      chaptersByParent: const {},
      pdfService: pdf,
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(_exportTooltip));
    await tester.pump();
    pdf.pending.single.completeError(Exception('disco lleno'));
    // The spinner animates while the dialog is open, so pump a fixed time
    // instead of settling.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('disco lleno'), findsOneWidget);
    expect(platform.opened, isEmpty);
    await tester.tap(find.text('Aceptar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(AlertDialog), findsNothing);
    expect(_exportButton(tester).onPressed, isNotNull);
  });

  testWidgets('book-recipe-exchange: Export from the book page', (tester) async {
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1'),
      chaptersByParent: const {},
    ));
    await tester.pumpAndSettle();

    // Cancelled at the (fake) save dialog: only the suggested name matters.
    await tester.tap(find.byTooltip('Exportar libro (.libro)'));
    await tester.pumpAndSettle();
    expect(platform.suggestedNames, ['Libro book-1.libro']);

    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1', chapterId: 'c1'),
      chaptersByParent: const {},
    ));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Exportar libro (.libro)'), findsNothing);
  });

  testWidgets('pdf-export: No print button on chapter pages', (tester) async {
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1', chapterId: 'c1'),
      chaptersByParent: const {},
    ));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Editar capítulo'), findsOneWidget);
    expect(find.byTooltip(_exportTooltip), findsNothing);
  });

  // Setas > Boletus > Boletus a la plancha; Setas > Setas al ajillo; Postres (empty).
  final setasTree = <String?, List<ItemSummary>>{
    null: [ItemSummary(id: 'setas', title: 'Setas'), ItemSummary(id: 'postres', title: 'Postres')],
    'setas': [ItemSummary(id: 'boletus', title: 'Boletus')],
  };
  final setasRecipes = <String, List<ItemSummary>>{
    'setas': [ItemSummary(id: 'r1', title: 'Setas al ajillo')],
    'boletus': [ItemSummary(id: 'r2', title: 'Boletus a la plancha')],
  };
  Finder indexEntry(String title) =>
      find.descendant(of: find.byKey(const Key('book-index')), matching: find.text(title));

  testWidgets('library-browsing: Open a book', (tester) async {
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1'),
      chaptersByParent: setasTree,
      recipesByChapter: setasRecipes,
      bookPresentation: 'Presentación del libro.',
    ));
    await tester.pumpAndSettle();

    final presentation = tester.getTopLeft(find.textContaining('Presentación del libro.')).dy;
    final index = tester.getTopLeft(find.text('Índice')).dy;
    final chapters = tester.getTopLeft(find.text('Capítulos')).dy;
    expect(presentation, lessThan(index));
    expect(index, lessThan(chapters));
  });

  testWidgets('library-browsing: Collapsed by default', (tester) async {
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1'),
      chaptersByParent: setasTree,
      recipesByChapter: setasRecipes,
    ));
    await tester.pumpAndSettle();

    expect(indexEntry('Setas'), findsOneWidget);
    expect(indexEntry('Postres'), findsOneWidget);
    expect(indexEntry('Boletus'), findsNothing);
    expect(indexEntry('Setas al ajillo'), findsNothing);
    // Only "Setas" has contents, so only it gets an expand button.
    expect(find.byTooltip('Desplegar'), findsOneWidget);
  });

  testWidgets('library-browsing: Indented entries in order', (tester) async {
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1'),
      chaptersByParent: setasTree,
      recipesByChapter: setasRecipes,
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Desplegar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Desplegar'));
    await tester.pumpAndSettle();

    final titles = ['Setas', 'Boletus', 'Boletus a la plancha', 'Setas al ajillo', 'Postres'];
    final tops = titles.map((t) => tester.getTopLeft(indexEntry(t)).dy).toList();
    for (var i = 1; i < tops.length; i++) {
      expect(tops[i], greaterThan(tops[i - 1]), reason: '${titles[i]} after ${titles[i - 1]}');
    }
    double left(String t) => tester.getTopLeft(indexEntry(t)).dx;
    expect(left('Boletus'), greaterThan(left('Setas')));
    expect(left('Boletus a la plancha'), greaterThan(left('Boletus')));
    expect(left('Setas al ajillo'), greaterThan(left('Setas')));
    expect(left('Postres'), left('Setas'));
  });

  testWidgets('library-browsing: Expand and collapse', (tester) async {
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1'),
      chaptersByParent: setasTree,
      recipesByChapter: setasRecipes,
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Desplegar'));
    await tester.pumpAndSettle();
    expect(indexEntry('Boletus'), findsOneWidget);
    expect(indexEntry('Setas al ajillo'), findsOneWidget);
    expect(indexEntry('Boletus a la plancha'), findsNothing, reason: 'one level at a time');

    await tester.tap(find.byTooltip('Desplegar'));
    await tester.pumpAndSettle();
    expect(indexEntry('Boletus a la plancha'), findsOneWidget);

    // Collapsing "Setas" hides everything under it.
    await tester.tap(find.byTooltip('Plegar').first);
    await tester.pumpAndSettle();
    for (final t in ['Boletus', 'Boletus a la plancha', 'Setas al ajillo']) {
      expect(indexEntry(t), findsNothing);
    }

    // Re-expanding restores the expanded sub-chapter.
    await tester.tap(find.byTooltip('Desplegar'));
    await tester.pumpAndSettle();
    expect(indexEntry('Boletus a la plancha'), findsOneWidget);
  });

  testWidgets('library-browsing: No index without chapters', (tester) async {
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1'),
      chaptersByParent: const {},
    ));
    await tester.pumpAndSettle();
    expect(find.text('Índice'), findsNothing);

    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1', chapterId: 'setas'),
      chaptersByParent: setasTree,
      recipesByChapter: setasRecipes,
    ));
    await tester.pumpAndSettle();
    expect(find.text('Índice'), findsNothing);
  });

  testWidgets('book with no chapters shows Spanish empty state', (tester) async {
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1'),
      chaptersByParent: const {},
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('todavía no tiene capítulos'), findsOneWidget);
  });

  testWidgets('top-level chapters render as cards', (tester) async {
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1'),
      chaptersByParent: {
        null: [
          ItemSummary(id: 'c1', title: 'Entrantes', description: 'Para abrir boca'),
          ItemSummary(id: 'c2', title: 'Guisos'),
        ],
      },
    ));
    await tester.pumpAndSettle();
    expect(find.byType(ItemCard), findsNWidgets(2));
    expect(find.descendant(of: find.byType(ItemCard), matching: find.text('Entrantes')),
        findsOneWidget);
    expect(find.text('Para abrir boca'), findsOneWidget);
  });

  testWidgets('nested level lists subchapters of the chapter', (tester) async {
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1', chapterId: 'c1'),
      chaptersByParent: {
        'c1': [ItemSummary(id: 'c1-1', title: 'Preparación')],
      },
    ));
    await tester.pumpAndSettle();
    expect(find.text('Subcapítulos'), findsOneWidget);
    expect(find.text('Preparación'), findsOneWidget);
  });

  testWidgets('book introduction is shown in full above its chapters', (tester) async {
    const intro = 'Primer párrafo de la introducción del libro.\n\n'
        'Segundo párrafo completo, sin recortar.\n';
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1'),
      chaptersByParent: {
        null: [ItemSummary(id: 'c1', title: 'Entrantes')],
      },
      bookPresentation: intro,
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('Primer párrafo de la introducción del libro.'), findsOneWidget);
    expect(find.textContaining('Segundo párrafo completo, sin recortar.'), findsOneWidget);
    expect(find.byTooltip('Editar libro'), findsOneWidget);
  });

  testWidgets('chapter introduction is shown in full above its content', (tester) async {
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1', chapterId: 'c1'),
      chaptersByParent: const {},
      chapterPresentation: 'Introducción completa del capítulo.',
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining('Introducción completa del capítulo.'), findsOneWidget);
    expect(find.byTooltip('Editar capítulo'), findsOneWidget);
  });
}
