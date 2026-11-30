// Widget-level acceptance tests: one test per spec scenario, named
// '<capability>: <scenario>' after openspec/specs/<capability>/spec.md.
// No real database here (FakeAsync + sqflite FFI deadlock): providers and
// services are faked.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:recetarios/app/boot_screens.dart';
import 'package:recetarios/app/platform_services.dart';
import 'package:recetarios/app/providers.dart';
import 'package:recetarios/data/local/image_store.dart';
import 'package:recetarios/data/local/local_repository.dart';
import 'package:recetarios/data/models.dart';
import 'package:recetarios/data/table_data.dart';
import 'package:recetarios/features/books/book_list_screen.dart';
import 'package:recetarios/features/chapters/chapter_list_screen.dart';
import 'package:recetarios/features/recipes/recipe_view_screen.dart';
import 'package:recetarios/features/search/search_screen.dart';
import 'package:recetarios/l10n/app_localizations.dart';
import 'package:recetarios/widgets/favorite_toggle.dart';
import 'package:recetarios/widgets/item_card.dart';
import 'package:recetarios/widgets/markdown_editor.dart';
import 'package:recetarios/widgets/markdown_view.dart';
import 'package:recetarios/widgets/table_editor_dialog.dart';

import '../helpers/fake_platform_services.dart';


const _hash = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

/// Image store that "ingests" without a database.
class _FakeImageStore implements ImageStore {
  @override
  Future<Map<String, dynamic>> ingest(Uint8List bytes) async => {'hash': _hash, 'ext': 'png'};
  @override
  String? pathFor(String hash) => null;
  @override
  bool exists(String hash) => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Repository whose search finds nothing; everything else is unused here.
class _EmptySearchRepository implements LocalRepository {
  @override
  Future<List<SearchResult>> search(String query) async => [];
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app(Widget home, {List overrides = const [], Duration? Function(int, Object)? retry}) => ProviderScope(
      key: UniqueKey(), // fresh container per pumpWidget
      retry: retry,
      overrides: [...overrides],
      child: MaterialApp(
        locale: const Locale('es'),
        supportedLocales: const [Locale('es')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: home,
      ),
    );

/// Opens [TableEditorDialog] from a button and captures its result.
class _TableHost extends StatefulWidget {
  const _TableHost(this.initial, this.imageStore);
  final TableData initial;
  final ImageStore imageStore;
  @override
  State<_TableHost> createState() => _TableHostState();
}

class _TableHostState extends State<_TableHost> {
  TableData? result;
  bool closed = false;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: TextButton(
          onPressed: () async {
            result = await TableEditorDialog.show(context, widget.initial, widget.imageStore, 1);
            closed = true;
          },
          child: const Text('abrir'),
        ),
      );
}

void main() {
  tearDown(PlatformServices.reset);

  // ------------------------------------------------------------ app-platform

  testWidgets('app-platform: Database cannot be opened', (tester) async {
    await tester.pumpWidget(const BootFailure(error: 'disco lleno'));
    expect(find.textContaining('No se ha podido abrir la base de datos.'), findsOneWidget);
    expect(find.textContaining('disco lleno'), findsOneWidget);
  });

  testWidgets('app-platform: Retry after an error', (tester) async {
    var calls = 0;
    await tester.pumpWidget(_app(const BookListScreen(), 
        // Riverpod 3 retries failed providers automatically; turn that off so
        // the error state (and its Reintentar button) is reachable.
        retry: (int _, Object _) => null,
        overrides: [
      imageStoreProvider.overrideWithValue(ImageStore.forTest()),
      favoriteRecipesProvider.overrideWith((ref) async => const []),
      favoriteChaptersProvider.overrideWith((ref) async => const []),
      bookListProvider.overrideWith((ref) async {
        calls++;
        if (calls == 1) throw Exception('fallo de lectura');
        return [ItemSummary(id: 'b1', title: 'Recuperado')];
      }),
    ]));
    await tester.pumpAndSettle();
    expect(find.textContaining('fallo de lectura'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Recuperado'), findsOneWidget);
    expect(calls, 2);
  });

  // --------------------------------------------------------- content-editing

  testWidgets('content-editing: Add a column', (tester) async {
    await tester.pumpWidget(_app(_TableHost(TableData.blank(), _FakeImageStore())));
    final cols = TableData.blank().cells.first.length;
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Tabla 1'), findsOneWidget);

    await tester.tap(find.text('Añadir columna'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();

    final host = tester.state<_TableHostState>(find.byType(_TableHost));
    expect(host.result!.cells.first.length, cols + 1);
  });

  testWidgets('content-editing: Cancel table edit', (tester) async {
    await tester.pumpWidget(_app(_TableHost(TableData.blank(), _FakeImageStore())));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Añadir fila'));
    await tester.enterText(find.byType(TextField).first, 'cambiado');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cancelar'));
    await tester.pumpAndSettle();

    final host = tester.state<_TableHostState>(find.byType(_TableHost));
    expect(host.closed, isTrue);
    expect(host.result, isNull);
  });

  testWidgets('content-editing: Image inside a table cell', (tester) async {
    FakePlatformServices().install().fileQueue.add(Uint8List.fromList([1, 2, 3]));
    await tester.pumpWidget(_app(_TableHost(TableData.blank(), _FakeImageStore())));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Insertar imagen aquí').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();

    final result = tester.state<_TableHostState>(find.byType(_TableHost)).result!;
    expect(result.cells.first.first, contains('image://$_hash'));
  });

  testWidgets('content-editing: Unrepresentable content', (tester) async {
    await tester.pumpWidget(_app(Scaffold(
      body: MarkdownEditor(
        initialMarkdown: 'Antes\n\n```\ncódigo\n```',
        imageStore: ImageStore.forTest(),
        onChanged: (_) {},
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.byKey(MarkdownEditor.sourceFieldKey), findsOneWidget);

    await tester.tap(find.byTooltip('Fuente'));
    await tester.pumpAndSettle();
    expect(find.textContaining('solo se pueden editar en modo fuente'), findsOneWidget);
    expect(find.byKey(MarkdownEditor.sourceFieldKey), findsOneWidget);
  });

  testWidgets('content-editing: Wide table', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final header = '| ${List.generate(12, (i) => 'Columna $i').join(' | ')} |';
    final sep = '|${' --- |' * 12}';
    final row = '| ${List.generate(12, (i) => 'valor $i').join(' | ')} |';
    await tester.pumpWidget(_app(Scaffold(
      body: SingleChildScrollView(
        child: MarkdownView(markdown: '$header\n$sep\n$row', imageStore: ImageStore.forTest()),
      ),
    )));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull, reason: 'no overflow');
    final scroller = tester.widget<SingleChildScrollView>(
      find.ancestor(of: find.byType(Table), matching: find.byType(SingleChildScrollView)).first,
    );
    expect(scroller.scrollDirection, Axis.horizontal);
  });

  testWidgets('content-editing: Back with unsaved changes', (tester) async {
    final recipe = Recipe(
      id: 'r1',
      title: 'Tortilla',
      introduction: '',
      ingredients: IngredientsList(groups: [IngredientGroup(items: ['Huevos'])]),
      preparation: 'Batir.',
    );
    await tester.pumpWidget(_app(
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const RecipeViewScreen(recipeId: 'r1'),
            )),
            child: const Text('abrir'),
          ),
        ),
      ),
      overrides: [
        imageStoreProvider.overrideWithValue(ImageStore.forTest()),
        favoriteRecipeIdsProvider.overrideWith((ref) async => <String>{}),
        recipeDetailProvider.overrideWith((ref, id) async => recipe),
      ],
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Tortilla').first, 'Cambiada');
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Cambios sin guardar'), findsOneWidget);
    expect(find.text('Seguir editando'), findsOneWidget);
    expect(find.text('Descartar'), findsOneWidget);
  });

  // --------------------------------------------------------------- favorites

  testWidgets('favorites: No heart on books', (tester) async {
    await tester.pumpWidget(_app(const BookListScreen(), overrides: [
      imageStoreProvider.overrideWithValue(ImageStore.forTest()),
      favoriteRecipesProvider.overrideWith((ref) async => const []),
      favoriteChaptersProvider.overrideWith((ref) async => const []),
      bookListProvider.overrideWith((ref) async => [ItemSummary(id: 'b1', title: 'Libro')]),
    ]));
    await tester.pumpAndSettle();
    expect(find.text('Libro'), findsOneWidget);
    expect(find.byType(FavoriteToggle), findsNothing);

    // The book's own page (its chapter list) has no heart either.
    await tester.pumpWidget(_app(const ChapterListScreen(bookId: 'b1'), overrides: [
      imageStoreProvider.overrideWithValue(ImageStore.forTest()),
      favoriteChapterIdsProvider.overrideWith((ref) async => <String>{}),
      chapterListProvider.overrideWith((ref, args) async => <ItemSummary>[]),
      bookDetailProvider.overrideWith((ref, id) async => BookDetail(id: id, title: 'Libro', presentation: '')),
    ]));
    await tester.pumpAndSettle();
    expect(find.byType(FavoriteToggle), findsNothing);
  });

  // -------------------------------------------------------- library-browsing

  testWidgets('library-browsing: Long title', (tester) async {
    await tester.pumpWidget(_app(Scaffold(
      body: SizedBox(
        width: 200,
        height: 300,
        child: ItemCard(title: 'Un título larguísimo ' * 10),
      ),
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final title = tester.widget<Text>(find.textContaining('Un título larguísimo'));
    expect(title.overflow, TextOverflow.ellipsis);
    expect(title.maxLines, isNotNull);
  });

  // ----------------------------------------------------------- recipe-search

  testWidgets('recipe-search: No matches', (tester) async {
    await tester.pumpWidget(_app(const SearchScreen(), overrides: [
      repositoryProvider.overrideWithValue(_EmptySearchRepository()),
    ]));
    await tester.enterText(find.byType(TextField), 'paella');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('No se han encontrado recetas para «paella»'), findsOneWidget);
  });
}
