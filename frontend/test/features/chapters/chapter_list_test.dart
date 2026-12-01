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
import 'package:recetarios/l10n/app_localizations.dart';
import 'package:recetarios/widgets/item_card.dart';

import '../../helpers/test_database.dart';

Future<Widget> _wrap(
  Widget child, {
  required Map<String?, List<ItemSummary>> chaptersByParent,
  String bookPresentation = '',
  String chapterPresentation = '',
  PdfService? pdfService,
}) async {
  final imageStore = await testImageStore();
  return ProviderScope(
    overrides: [
      imageStoreProvider.overrideWithValue(imageStore),
      if (pdfService != null) pdfServiceProvider.overrideWithValue(pdfService),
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
  Future<Uint8List?> pickFileBytes(List<XTypeGroup> types) async => null;

  @override
  Future<String?> libraryExportPath(String suggestedName, List<XTypeGroup> types) async => null;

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

  testWidgets('pdf-export: No print button on chapter pages', (tester) async {
    await tester.pumpWidget(await _wrap(
      const ChapterListScreen(bookId: 'book-1', chapterId: 'c1'),
      chaptersByParent: const {},
    ));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Editar capítulo'), findsOneWidget);
    expect(find.byTooltip(_exportTooltip), findsNothing);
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
    expect(find.text('Entrantes'), findsOneWidget);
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
