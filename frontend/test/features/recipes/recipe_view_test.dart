import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:recetarios/app/providers.dart';
import 'package:recetarios/data/models.dart';
import 'package:recetarios/features/recipes/recipe_list_section.dart';
import 'package:recetarios/features/recipes/recipe_view_screen.dart';
import 'package:recetarios/l10n/app_localizations.dart';
import 'package:recetarios/widgets/item_card.dart';

import '../../helpers/test_database.dart';

Future<Widget> _app(Widget child, {List<ItemSummary>? recipes, Recipe? recipe}) async {
  final imageStore = await testImageStore();
  return ProviderScope(
    overrides: [
      imageStoreProvider.overrideWithValue(imageStore),
      favoriteRecipeIdsProvider.overrideWith((ref) async => <String>{}),
      favoriteChapterIdsProvider.overrideWith((ref) async => <String>{}),
      if (recipes != null)
        recipeListProvider.overrideWith((ref, chapterId) async => recipes),
      if (recipe != null) recipeDetailProvider.overrideWith((ref, id) async => recipe),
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
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

Recipe _recipe() => Recipe(
      id: 'r1',
      title: 'Tortilla',
      introduction: 'INTRO-TEXT con **énfasis**.',
      ingredients: IngredientsList(servings: '4', groups: [
        IngredientGroup(items: ['2 huevos']),
        IngredientGroup(title: 'Para el aliño', items: ['Aceite']),
      ]),
      preparation: 'PREP-TEXT',
      note: 'Una nota',
    );

void main() {
  testWidgets('toggle switches between detailed and titles-only modes', (tester) async {
    final items = [
      ItemSummary(id: 'r1', title: 'Tortilla', description: 'Con cebolla'),
      ItemSummary(id: 'r2', title: 'Gazpacho', description: 'Frío'),
    ];
    await tester.pumpWidget(await _app(
      const RecipeListSection(bookId: 'b', chapterId: 'c'),
      recipes: items,
    ));
    await tester.pumpAndSettle();

    expect(find.text('Con cebolla'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(find.text('Tortilla'), findsOneWidget);
    expect(find.text('Con cebolla'), findsNothing);
    final compactCards =
        tester.widgetList<ItemCard>(find.byType(ItemCard)).where((c) => c.compact);
    expect(compactCards.length, 2);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Con cebolla'), findsOneWidget);
  });

  final twoRecipes = [
    ItemSummary(id: 'r1', title: 'Tortilla', description: 'Con cebolla'),
    ItemSummary(id: 'r2', title: 'Gazpacho', description: 'Frío'),
  ];

  Future<void> pumpHeaderAt(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(await _app(
      const RecipeListSection(bookId: 'b', chapterId: 'c'),
      recipes: twoRecipes,
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('library-browsing: Header on a phone', (tester) async {
    await pumpHeaderAt(tester, const Size(360, 800));

    expect(tester.takeException(), isNull);
    for (final finder in [
      find.text('Recetas'),
      find.text('Añadir receta'),
      find.byType(Switch),
      find.text('Solo títulos'),
    ]) {
      expect(finder, findsOneWidget);
      final rect = tester.getRect(finder);
      expect(rect.left, greaterThanOrEqualTo(0), reason: '$finder');
      expect(rect.right, lessThanOrEqualTo(360), reason: '$finder');
    }
  });

  testWidgets('library-browsing: Header on a wide screen', (tester) async {
    await pumpHeaderAt(tester, const Size(1280, 800));

    expect(tester.takeException(), isNull);
    expect(tester.getCenter(find.byType(Switch)).dy,
        moreOrLessEquals(tester.getCenter(find.text('Recetas')).dy, epsilon: 1));
    expect(tester.getCenter(find.text('Añadir receta')).dy,
        moreOrLessEquals(tester.getCenter(find.text('Recetas')).dy, epsilon: 1));
  });

  testWidgets('recipe view shows introduction, then ingredients, then preparation',
      (tester) async {
    await tester.pumpWidget(await _app(
      RecipeContentView(recipe: _recipe()),
      recipe: _recipe(),
    ));
    await tester.pumpAndSettle();

    final introY = tester.getTopLeft(find.textContaining('INTRO-TEXT')).dy;
    final ingredientsY = tester.getTopLeft(find.text('Ingredientes')).dy;
    final prepY = tester.getTopLeft(find.text('Preparación')).dy;
    expect(introY, lessThan(ingredientsY));
    expect(ingredientsY, lessThan(prepY));

    expect(find.text('Para 4 personas'), findsOneWidget);
    expect(find.text('Para el aliño'), findsOneWidget);
    expect(find.textContaining('2 huevos'), findsOneWidget);
    expect(find.text('Una nota'), findsOneWidget);
  });

  group('library-browsing: Recipe page actions', () {
    Future<void> openRecipe(WidgetTester tester, {String title = 'Tortilla'}) async {
      final recipe = Recipe(
        id: 'r1',
        title: title,
        introduction: '',
        ingredients: IngredientsList(groups: []),
        preparation: '',
      );
      final imageStore = await testImageStore();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          imageStoreProvider.overrideWithValue(imageStore),
          favoriteRecipeIdsProvider.overrideWith((ref) async => <String>{}),
          recipeDetailProvider.overrideWith((ref, id) async => recipe),
        ],
        child: const MaterialApp(
          locale: Locale('es'),
          supportedLocales: [Locale('es')],
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: RecipeViewScreen(recipeId: 'r1'),
        ),
      ));
      await tester.pumpAndSettle();
    }

    Finder inBar(Finder f) => find.descendant(of: find.byType(AppBar), matching: f);

    testWidgets('library-browsing: Actions on the recipe page', (tester) async {
      await openRecipe(tester);
      expect(inBar(find.byTooltip('Añadir a favoritos')), findsOneWidget);
      expect(inBar(find.byTooltip('Editar')), findsOneWidget);
      expect(inBar(find.byTooltip('Mostrar menú')), findsOneWidget);
      for (final gone in ['Imprimir', 'Exportar receta', 'Eliminar receta']) {
        expect(find.byTooltip(gone), findsNothing, reason: gone);
      }

      // While editing, none of the actions.
      await tester.tap(inBar(find.byTooltip('Editar')));
      await tester.pumpAndSettle();
      expect(inBar(find.byTooltip('Mostrar menú')), findsNothing);
      expect(inBar(find.byTooltip('Editar')), findsNothing);
    });

    testWidgets('library-browsing: Actions from the menu', (tester) async {
      await openRecipe(tester);
      await tester.tap(inBar(find.byTooltip('Mostrar menú')));
      await tester.pumpAndSettle();
      expect(find.text('Imprimir'), findsOneWidget);
      expect(find.text('Exportar receta'), findsOneWidget);
      await tester.tap(find.text('Eliminar receta'));
      await tester.pumpAndSettle();
      expect(find.text('Se eliminará la receta «Tortilla». ¿Continuar?'), findsOneWidget);
    });

    testWidgets('library-browsing: Longer title on a phone', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await openRecipe(tester, title: 'Tortilla de patatas con cebolla');

      // The title gets the bar minus three 48 px buttons and the bar's 16 px
      // side paddings: 184 px, room for "Tortilla de" (~120 px in the app's
      // font; the test font draws every letter as a full square, so the text
      // itself can't be measured here). With five buttons it was 88 px.
      final title = find.text('Tortilla de patatas con cebolla');
      expect(tester.getSize(title).width, greaterThanOrEqualTo(360 - 3 * 48 - 2 * 16));
    });
  });
}
