// End-to-end: library-structure, library-browsing and content-editing
// scenarios on the real app. Run: flutter test integration_test -d windows
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:recetarios/widgets/markdown_editor.dart';

import 'harness.dart';

Uint8List _png() => img.encodePng(img.Image(width: 8, height: 8));

void main() {

  Finder cardOf(String title) =>
      find.ancestor(of: find.text(title), matching: find.byType(Card)).first;

  /// A title inside a card (the book page's index repeats chapter titles).
  Finder cardTitle(String title) =>
      find.descendant(of: find.byType(Card), matching: find.text(title));

  testWidgets(
      'library-browsing: App start / library-structure: Create a book, '
      'Add a subchapter, New recipe opens in edit mode', (tester) async {
    final h = await AppHarness.start(tester);

    // library-browsing: App start
    await h.waitFor(find.text('Recetarios de mamá'));
    expect(find.text('Favoritos'), findsOneWidget);
    expect(find.textContaining('Todavía no hay libros'), findsOneWidget);

    // library-structure: Create a book
    await h.tapText('Añadir libro');
    await h.fillFormAndSave('Cocina de casa');
    await h.waitFor(find.text('Cocina de casa'));

    await h.tapText('Cocina de casa');
    await h.tapText('Añadir capítulo');
    await h.fillFormAndSave('Arroces');
    await h.tapText('Arroces');
    // library-structure: Add a subchapter
    await h.tapText('Añadir capítulo');
    await h.fillFormAndSave('Paellas');
    await h.waitFor(find.text('Subcapítulos'));
    expect(find.text('Paellas'), findsOneWidget);

    // library-structure: New recipe opens in edit mode
    await h.tapText('Añadir receta');
    await h.enterText(find.byType(TextField), 'Arroz al horno');
    await h.tapText('Aceptar');
    await h.waitFor(find.text('Guardar'));
    expect(find.text('Descartar cambios'), findsOneWidget);
    await h.tapText('Guardar');
    await h.waitFor(find.byTooltip('Editar'));
  });

  testWidgets(
      'library-structure: Reorder books or chapters, Reorder recipes in a chapter',
      (tester) async {
    final h = await AppHarness.start(tester);
    final repo = h.repo;
    final a = await repo.createBook(title: 'Libro A');
    await repo.createBook(title: 'Libro B');
    await repo.createChapter(a.id, title: 'Cap 1');
    await repo.createChapter(a.id, title: 'Cap 2');
    final c3 = await repo.createChapter(a.id, title: 'Cap 3');
    for (final t in ['Receta X', 'Receta Y', 'Receta Z']) {
      await repo.createRecipe(c3.id, {'title': t});
    }
    await h.restart();

    // Books: move "Libro B" up.
    await h.openCardMenu('Libro B');
    await h.tapText('Subir');
    // Chapters: move "Cap 1" down.
    await h.tapText('Libro A');
    await h.openCardMenu('Cap 1');
    await h.tapText('Bajar');
    // Recipes: drag "Receta X" below "Receta Z".
    await h.tapText('Cap 3');
    await h.waitFor(find.text('Receta X'));
    final handle = find.descendant(of: cardOf('Receta X'), matching: find.byIcon(Icons.drag_handle));
    final rowHeight = tester.getSize(cardOf('Receta X')).height;
    await tester.timedDrag(handle, Offset(0, rowHeight * 2.6), const Duration(milliseconds: 800));
    await h.settle();

    // Reading order of the cards (top to bottom, then left to right); the
    // book page's index repeats chapter titles, so look inside cards only.
    Finder inCard(String title) =>
        find.descendant(of: find.byType(Card), matching: find.text(title));
    List<String> order(List<String> titles) => [...titles]..sort((p, q) {
        final a = tester.getTopLeft(inCard(p));
        final b = tester.getTopLeft(inCard(q));
        return a.dy != b.dy ? a.dy.compareTo(b.dy) : a.dx.compareTo(b.dx);
      });

    await h.restart();
    await h.waitFor(find.text('Libro B'));
    expect(order(['Libro A', 'Libro B']), ['Libro B', 'Libro A']);
    await h.tapText('Libro A');
    await h.waitFor(find.text('Cap 1'));
    expect(order(['Cap 1', 'Cap 2', 'Cap 3']), ['Cap 2', 'Cap 1', 'Cap 3']);
    await h.tapText('Cap 3');
    await h.waitFor(find.text('Receta X'));
    expect(order(['Receta X', 'Receta Y', 'Receta Z']), ['Receta Y', 'Receta Z', 'Receta X']);
  });

  testWidgets('library-structure: Cancel deletion, Delete a chapter', (tester) async {
    final h = await AppHarness.start(tester);
    final repo = h.repo;
    final b = await repo.createBook(title: 'Libro');
    final keep = await repo.createChapter(b.id, title: 'Se queda');
    final gone = await repo.createChapter(b.id, title: 'Se va');
    final sub = await repo.createChapter(b.id, title: 'Sub', parentChapterId: gone.id);
    final r = await repo.createRecipe(sub.id, {'title': 'Fabada', 'preparation': 'Cocer las fabes.'});
    await repo.createRecipe(keep.id, {'title': 'Gazpacho'});
    await repo.addFavoriteRecipe(r.id);
    await h.restart();

    await h.tapText('Libro');
    // Cancel deletion
    await h.openCardMenu('Se va');
    await h.tapText('Eliminar capítulo');
    await h.tapText('Cancelar');
    expect(cardTitle('Se va'), findsOneWidget);
    // Delete a chapter (gone from its card and from the book's index)
    await h.openCardMenu('Se va');
    await h.tapText('Eliminar capítulo');
    await h.tapText('Eliminar');
    expect(find.text('Se va'), findsNothing);
    expect(cardTitle('Se queda'), findsOneWidget);

    // Its subchapter's recipe is gone from favorites and from search too.
    await h.back();
    await h.tapText('Favoritos');
    await h.waitFor(find.textContaining('no tienes recetas favoritas'));
    await h.back();
    await h.tapTooltip('Buscar');
    await h.enterText(find.byType(TextField), 'fabes');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await h.waitFor(find.textContaining('No se han encontrado recetas'));
  });

  testWidgets('content-editing: Remove cover image, Change recipe image', (tester) async {
    final h = await AppHarness.start(tester);
    final repo = h.repo;
    final b = await repo.createBook(title: 'Libro');
    final c = await repo.createChapter(b.id, title: 'Cap');
    await repo.createRecipe(c.id, {'title': 'Tortilla'});
    await h.restart();

    // Book cover: choose, then remove.
    await h.openCardMenu('Libro');
    await h.tapText('Editar libro');
    h.platform.fileQueue.add(_png());
    await h.tapText('Elegir imagen');
    await h.tapText('Guardar');
    await h.waitFor(find.descendant(of: cardOf('Libro'), matching: find.byType(Image)));
    await h.openCardMenu('Libro');
    await h.tapText('Editar libro');
    await h.tapText('Quitar imagen');
    await h.tapText('Guardar');
    await h.waitFor(find.text('Libro'));
    expect(find.descendant(of: cardOf('Libro'), matching: find.byType(Image)), findsNothing);

    // Recipe image: shown in the recipe view and on its card.
    await h.tapText('Libro');
    await h.tapText('Cap');
    await h.tapText('Tortilla');
    await h.tapTooltip('Editar');
    h.platform.fileQueue.add(_png());
    await h.tapText('Elegir imagen');
    await h.tapText('Guardar');
    await h.waitFor(find.byType(Image));
    await h.back();
    await h.waitFor(find.descendant(of: cardOf('Tortilla'), matching: find.byType(Image)));
  });

  testWidgets(
      'library-browsing: Open a chapter from the index, Open a recipe from the index, '
      'Index follows the contents, Reopening the book', (tester) async {
    final h = await AppHarness.start(tester);
    final repo = h.repo;
    final b = await repo.createBook(title: 'Libro');
    final setas = await repo.createChapter(b.id, title: 'Setas');
    final boletus = await repo.createChapter(b.id, title: 'Boletus', parentChapterId: setas.id);
    await repo.createRecipe(boletus.id, {'title': 'Boletus a la plancha'});
    await repo.createRecipe(setas.id, {'title': 'Setas al ajillo'});
    await h.restart();

    await h.tapText('Libro');
    await h.waitFor(find.text('Índice'));
    expect(find.text('Boletus'), findsNothing, reason: 'collapsed by default');

    // Open a chapter from the index.
    await h.tapTooltip('Desplegar');
    await h.tapText('Boletus');
    await h.waitFor(find.text('Boletus a la plancha'));
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Boletus')), findsOneWidget);
    await h.back();
    await h.waitFor(find.text('Índice'));
    expect(find.text('Boletus'), findsOneWidget, reason: 'still expanded after going back');

    // Open a recipe from the index.
    await h.tapTooltip('Desplegar');
    await h.tapText('Boletus a la plancha');
    await h.waitFor(find.byTooltip('Editar'));

    // Index follows the contents: rename the recipe, go back.
    await h.tapTooltip('Editar');
    await h.enterText(find.byType(TextField), 'Boletus asados');
    await h.tapText('Guardar');
    await h.waitFor(find.byTooltip('Editar'));
    await h.back();
    await h.waitFor(find.text('Boletus asados'));
    expect(find.text('Boletus a la plancha'), findsNothing);
    expect(find.text('Setas al ajillo'), findsOneWidget);

    // Reopening the book: collapsed again.
    await h.back();
    await h.tapText('Libro');
    await h.waitFor(find.text('Índice'));
    expect(find.text('Boletus'), findsNothing);
    expect(find.text('Boletus asados'), findsNothing);
  });

  testWidgets('content-editing: Content round-trip', (tester) async {
    final h = await AppHarness.start(tester);
    final b = await h.repo.createBook(title: 'Libro');
    await h.repo.createChapter(b.id, title: 'Cap');
    await h.restart();

    const md = '## Primera parte\n\nTexto con **negrita**.\n\n- uno\n- dos\n\n'
        '| A | B |\n| --- | --- |\n| 1 | 2 |';
    await h.tapText('Libro');
    await h.tapText('Cap');
    await h.tapTooltip('Editar capítulo');
    await h.tapTooltip('Fuente');
    await h.enterText(find.byKey(MarkdownEditor.sourceFieldKey), md);
    await h.tapText('Guardar');

    // Rendered on the chapter page...
    await h.waitFor(find.text('Primera parte'));
    expect(find.byType(Table), findsOneWidget);
    // ...and still there after a restart.
    await h.restart();
    await h.tapText('Libro');
    await h.tapText('Cap');
    await h.waitFor(find.text('Primera parte'));
    expect(find.byType(Table), findsOneWidget);
    expect(find.textContaining('negrita', findRichText: true), findsWidgets);
  });
}
