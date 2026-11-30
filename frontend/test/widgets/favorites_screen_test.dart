import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:recetarios/app/providers.dart';
import 'package:recetarios/data/models.dart';
import 'package:recetarios/features/favorites/favorites_screen.dart';
import 'package:recetarios/l10n/app_localizations.dart';
import 'package:recetarios/widgets/item_card.dart';

import '../helpers/test_database.dart';

Future<Widget> _wrap({
  List<FavoriteRecipeItem> recipes = const [],
  List<FavoriteChapterItem> chapters = const [],
}) async {
  final imageStore = await testImageStore();
  return ProviderScope(
    overrides: [
      imageStoreProvider.overrideWithValue(imageStore),
      favoriteRecipesProvider.overrideWith((ref) async => recipes),
      favoriteChaptersProvider.overrideWith((ref) async => chapters),
      favoriteRecipeIdsProvider.overrideWith(
        (ref) async => recipes.map((f) => f.item.id).toSet(),
      ),
      favoriteChapterIdsProvider.overrideWith(
        (ref) async => chapters.map((f) => f.item.id).toSet(),
      ),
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
      home: FavoritesScreen(),
    ),
  );
}

FavoriteRecipeItem _recipe(String id, String title) => FavoriteRecipeItem(
      item: ItemSummary(id: id, title: title),
      bookId: 'b1',
      chapterId: 'c1',
    );

FavoriteChapterItem _chapter(String id, String title) => FavoriteChapterItem(
      item: ItemSummary(id: id, title: title),
      bookId: 'b1',
    );

void main() {
  testWidgets('Recipes tab is selected by default, in compact view', (tester) async {
    await tester.pumpWidget(await _wrap(recipes: [_recipe('r1', 'Tortilla')]));
    await tester.pumpAndSettle();

    expect(find.text('Tortilla'), findsOneWidget);
    final card = tester.widget<ItemCard>(find.byType(ItemCard));
    expect(card.compact, isTrue);
  });

  testWidgets('switching to the Chapters tab shows favorite chapters', (tester) async {
    await tester.pumpWidget(await _wrap(
      recipes: [_recipe('r1', 'Tortilla')],
      chapters: [_chapter('c1', 'Entrantes')],
    ));
    await tester.pumpAndSettle();

    expect(find.text('Entrantes'), findsNothing);

    await tester.tap(find.text('Capítulos'));
    await tester.pumpAndSettle();

    expect(find.text('Entrantes'), findsOneWidget);
    expect(find.text('Tortilla'), findsNothing);
  });

  testWidgets('empty Recipes tab shows the Spanish empty state', (tester) async {
    await tester.pumpWidget(await _wrap());
    await tester.pumpAndSettle();

    expect(find.textContaining('no tienes recetas favoritas'), findsOneWidget);
  });

  testWidgets('empty Chapters tab shows the Spanish empty state', (tester) async {
    await tester.pumpWidget(await _wrap());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Capítulos'));
    await tester.pumpAndSettle();

    expect(find.textContaining('no tienes capítulos favoritos'), findsOneWidget);
  });

  testWidgets('scroll position survives a push-then-pop round trip', (tester) async {
    final recipes = [for (var i = 0; i < 40; i++) _recipe('r$i', 'Receta $i')];
    await tester.pumpWidget(await _wrap(recipes: recipes));
    await tester.pumpAndSettle();

    final scrollable = find.descendant(
      of: find.byType(ReorderableListView),
      matching: find.byType(Scrollable),
    );
    await tester.drag(scrollable, const Offset(0, -2000));
    await tester.pumpAndSettle();
    final offsetBeforePush = tester.state<ScrollableState>(scrollable).position.pixels;
    expect(offsetBeforePush, greaterThan(0));

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('Detail'))));
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsOneWidget);

    navigator.pop();
    await tester.pumpAndSettle();

    final offsetAfterPop = tester.state<ScrollableState>(scrollable).position.pixels;
    expect(offsetAfterPop, offsetBeforePush);
  });
}
