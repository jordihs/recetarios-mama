// End-to-end: book-recipe-exchange scenarios (.libro and .receta files) on
// the real app, with the save dialog and file picker faked.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'harness.dart';

void main() {
  /// Cocina › Arroces › Paellas › Paella; Postres › Flanes › Flan.
  Future<({String cocina, String paellas, String paella})> seed(AppHarness h) async {
    final cocina = await h.repo.createBook(title: 'Cocina');
    final arroces = await h.repo.createChapter(cocina.id, title: 'Arroces');
    final paellas =
        await h.repo.createChapter(cocina.id, title: 'Paellas', parentChapterId: arroces.id);
    final paella = await h.repo.createRecipe(paellas.id, {
      'title': 'Paella',
      'preparation': 'Sofreír y añadir el azafrán.',
    });
    final postres = await h.repo.createBook(title: 'Postres');
    final flanes = await h.repo.createChapter(postres.id, title: 'Flanes');
    await h.repo.createRecipe(flanes.id, {'title': 'Flan'});
    await h.restart();
    return (cocina: cocina.id, paellas: paellas.id, paella: paella.id);
  }

  Map<String, dynamic> manifest(String path, String name) {
    final zip = ZipDecoder().decodeBytes(File(path).readAsBytesSync());
    return jsonDecode(utf8.decode(zip.findFile(name)!.content as List<int>))
        as Map<String, dynamic>;
  }

  testWidgets(
      'book-recipe-exchange: Export a book on desktop, Cancel a book import', (tester) async {
    final h = await AppHarness.start(tester);
    await seed(h);
    final out = p.join(await h.outputDir(), 'Cocina.libro');

    // Export a book on desktop: the save dialog suggests its title.
    h.platform.exportPathQueue.add(out);
    await h.openCardMenu('Cocina');
    await h.tapText('Exportar libro (.libro)');
    await h.waitFor(find.textContaining('Libro exportado en'));
    expect(h.platform.suggestedNames.last, 'Cocina.libro');
    final book = manifest(out, 'libro.json');
    expect(book['book']['title'], 'Cocina');
    expect(jsonEncode(book), isNot(contains('Flan')), reason: 'only that book');

    // Cancel a book import: the library already has "Cocina".
    h.platform.fileQueue.add(await File(out).readAsBytes());
    await h.openAppBarMenu();
    await h.tapText('Importar libro');
    await h.waitFor(find.text('Ya tienes el libro «Cocina»'));
    await h.tapText('Cancelar');
    expect((await h.repo.listBooks()).map((b) => b.title), ['Cocina', 'Postres']);
  });

  testWidgets('book-recipe-exchange: Export a recipe, Import into the original place',
      (tester) async {
    final h = await AppHarness.start(tester);
    final s = await seed(h);
    final out = p.join(await h.outputDir(), 'Paella.receta');

    // Export a recipe from its view.
    h.platform.exportPathQueue.add(out);
    await h.tapText('Cocina');
    await h.tapText('Arroces');
    await h.tapText('Paellas');
    await h.tapText('Paella');
    await h.tapTooltip('Exportar receta');
    await h.waitFor(find.textContaining('Receta exportada en'));
    expect(h.platform.suggestedNames.last, 'Paella.receta');
    final recipe = manifest(out, 'receta.json');
    expect(recipe['recipe']['title'], 'Paella');
    expect(recipe['origin']['book']['title'], 'Cocina');
    expect((recipe['origin']['chapters'] as List).map((c) => c['title']), ['Arroces', 'Paellas']);

    // Import into the original place: the recipe was deleted meanwhile.
    await h.repo.deleteRecipe(s.paella);
    await h.repo.createRecipe(s.paellas, {'title': 'Arroz negro'});
    await h.restart();
    h.platform.fileQueue.add(await File(out).readAsBytes());
    await h.openAppBarMenu();
    await h.tapText('Importar receta');
    await h.waitFor(find.text('Importar «Paella»'));
    await h.waitFor(find.text('Capítulo original: Arroces › Paellas'));
    expect(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('Cocina')),
      findsOneWidget,
      reason: 'book preselected',
    );
    await h.tap(find.widgetWithText(FilledButton, 'Importar'));
    await h.waitFor(find.text('Receta importada en Cocina › Arroces › Paellas'));
    expect((await h.repo.listRecipes(s.paellas)).map((r) => r.title), ['Arroz negro', 'Paella']);
  });
}
