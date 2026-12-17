// End-to-end: favorites scenarios on the real app (replaces the manual
// walkthrough tasks T028/T032 of spec 005).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {

  Finder heartIn(String title) => find.descendant(
        of: find.ancestor(of: find.text(title), matching: find.byType(Card)).first,
        matching: find.byType(IconButton),
      );

  /// Reading order of [titles] on screen.
  List<String> order(WidgetTester tester, List<String> titles) => [...titles]
    ..sort((a, b) => tester.getTopLeft(find.text(a).first).dy.compareTo(tester.getTopLeft(find.text(b).first).dy));

  testWidgets('favorites: Favorite a recipe, Unfavorite, New favorite on top', (tester) async {
    final h = await AppHarness.start(tester);
    final b = await h.repo.createBook(title: 'Libro');
    final c = await h.repo.createChapter(b.id, title: 'Cap');
    for (final t in ['Tortilla', 'Gazpacho', 'Paella']) {
      await h.repo.createRecipe(c.id, {'title': t});
    }
    await h.restart();

    // Favorite from the recipe list...
    await h.tapText('Libro');
    await h.tapText('Cap');
    await h.tap(find.descendant(
      of: find.ancestor(of: find.text('Tortilla'), matching: find.byType(Card)).first,
      matching: find.byTooltip('Añadir a favoritos'),
    ));
    // ...and from a recipe's detail view.
    await h.tapText('Gazpacho');
    await h.tapTooltip('Añadir a favoritos');
    expect(find.byTooltip('Quitar de favoritos'), findsOneWidget);
    await h.back();
    // The list shows both hearts filled.
    expect(find.descendant(of: heartIn('Tortilla'), matching: find.byIcon(Icons.favorite)), findsOneWidget);
    expect(find.descendant(of: heartIn('Gazpacho'), matching: find.byIcon(Icons.favorite)), findsOneWidget);
    expect(find.descendant(of: heartIn('Paella'), matching: find.byIcon(Icons.favorite_border)), findsOneWidget);

    // New favorite on top: Gazpacho (favorited second) is listed first.
    await h.back();
    await h.back();
    await h.tapText('Favoritos');
    await h.waitFor(find.text('Gazpacho'));
    expect(order(tester, ['Tortilla', 'Gazpacho']), ['Gazpacho', 'Tortilla']);

    // Unfavorite from the Favorites screen itself.
    await h.tap(find.descendant(
      of: find.ancestor(of: find.text('Tortilla'), matching: find.byType(Card)).first,
      matching: find.byTooltip('Quitar de favoritos'),
    ));
    await h.waitGone(find.text('Tortilla'));
    expect(find.text('Gazpacho'), findsOneWidget);
  });

  testWidgets('favorites: Drag to reorder', (tester) async {
    final h = await AppHarness.start(tester);
    final b = await h.repo.createBook(title: 'Libro');
    final c = await h.repo.createChapter(b.id, title: 'Cap');
    for (final t in ['Uno', 'Dos', 'Tres']) {
      final r = await h.repo.createRecipe(c.id, {'title': t});
      await h.repo.addFavoriteRecipe(r.id); // each goes on top: Tres, Dos, Uno
    }
    await h.restart();

    await h.tapText('Favoritos');
    await h.waitFor(find.text('Tres'));
    expect(order(tester, ['Uno', 'Dos', 'Tres']), ['Tres', 'Dos', 'Uno']);
    final row = find.ancestor(of: find.text('Tres'), matching: find.byType(Card)).first;
    await tester.timedDrag(
      find.descendant(of: row, matching: find.byIcon(Icons.drag_handle)),
      Offset(0, tester.getSize(row).height * 2.6),
      const Duration(milliseconds: 800),
    );
    await h.settle();

    await h.restart();
    await h.tapText('Favoritos');
    await h.waitFor(find.text('Tres'));
    expect(order(tester, ['Uno', 'Dos', 'Tres']), ['Dos', 'Uno', 'Tres']);
  });

  testWidgets('favorites: Back from a deep recipe', (tester) async {
    final h = await AppHarness.start(tester);
    final b = await h.repo.createBook(title: 'Libro');
    final c1 = await h.repo.createChapter(b.id, title: 'Nivel 1');
    final c2 = await h.repo.createChapter(b.id, title: 'Nivel 2', parentChapterId: c1.id);
    final c3 = await h.repo.createChapter(b.id, title: 'Nivel 3', parentChapterId: c2.id);
    for (var i = 0; i < 40; i++) {
      final r = await h.repo.createRecipe(c3.id, {'title': 'Receta $i'});
      await h.repo.addFavoriteRecipe(r.id); // Receta 39 ends up first
    }
    await h.restart();

    await h.tapText('Favoritos');
    // "Receta 2" is near the bottom of the list: scroll to it.
    await h.reveal(find.text('Receta 2'));
    expect(find.text('Receta 39').hitTestable(), findsNothing, reason: 'list scrolled');
    await h.tapText('Receta 2');
    await h.waitFor(find.byTooltip('Editar'));

    await h.back();
    // Back in Favorites (not in "Nivel 3"), with the recipe still in view.
    expect(find.text('Favoritos'), findsWidgets);
    expect(find.text('Nivel 3'), findsNothing);
    expect(find.text('Receta 2').hitTestable(), findsOneWidget);
  });

  testWidgets('favorites: Drill down from a favorite chapter', (tester) async {
    final h = await AppHarness.start(tester);
    final b = await h.repo.createBook(title: 'Libro');
    final c = await h.repo.createChapter(b.id, title: 'Postres');
    await h.repo.createRecipe(c.id, {'title': 'Flan'});
    await h.repo.addFavoriteChapter(c.id);
    await h.restart();

    await h.tapText('Favoritos');
    await h.tapText('Capítulos');
    await h.tapText('Postres');
    await h.tapText('Flan');
    await h.waitFor(find.byTooltip('Editar'));

    await h.back();
    await h.waitFor(find.text('Flan')); // the chapter's own page
    expect(find.text('Postres'), findsWidgets);
    await h.back();
    await h.waitFor(find.text('Capítulos'));
    expect(find.text('Postres').hitTestable(), findsOneWidget); // Favorites, Chapters tab
    expect(find.text('Flan'), findsNothing);
  });

  testWidgets('favorites: Delete a favorite recipe', (tester) async {
    final h = await AppHarness.start(tester);
    final b = await h.repo.createBook(title: 'Libro');
    final c = await h.repo.createChapter(b.id, title: 'Cap');
    final r = await h.repo.createRecipe(c.id, {'title': 'Tortilla'});
    await h.repo.addFavoriteRecipe(r.id);
    await h.restart();

    await h.tapText('Libro');
    await h.tapText('Cap');
    await h.tapText('Tortilla');
    await h.openAppBarMenu();
    await h.tapText('Eliminar receta');
    await h.tapText('Eliminar');
    // Deleting closes the recipe page by itself and refreshes the chapter's
    // list; pressing Back before that would close it twice over.
    await h.waitGone(find.text('Tortilla'));
    await h.back();
    await h.back();
    await h.tapText('Favoritos');
    await h.waitFor(find.textContaining('no tienes recetas favoritas'));
  });
}
