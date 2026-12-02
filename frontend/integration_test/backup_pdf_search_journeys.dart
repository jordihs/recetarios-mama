// End-to-end: library-backup, pdf-export, app-platform settings and
// recipe-search scenarios on the real app.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'harness.dart';

void main() {

  Future<void> seed(AppHarness h) async {
    final b = await h.repo.createBook(title: 'Libro');
    final c = await h.repo.createChapter(b.id, title: 'Cap');
    await h.repo.createRecipe(c.id, {
      'title': 'Tortilla de patatas',
      'introduction': 'La de la abuela.',
      'preparation': 'Freír las patatas y cuajar.',
    });
    await h.restart();
  }

  testWidgets('library-backup: Export on desktop, Confirmed restore, Cancelled restore',
      (tester) async {
    final h = await AppHarness.start(tester);
    await seed(h);
    final out = p.join(await h.outputDir(), 'biblioteca.recetarios');

    // Export on desktop: written where the (fake) save dialog says.
    h.platform.exportPathQueue.add(out);
    await h.openAppBarMenu();
    await h.tapText('Exportar biblioteca');
    await h.waitFor(find.textContaining('Biblioteca exportada en'));
    expect(File(out).existsSync(), isTrue);

    // Change the library after the backup.
    await h.repo.createBook(title: 'Libro nuevo');
    await h.restart();
    await h.waitFor(find.text('Libro nuevo'));

    // Cancelled restore: nothing changes.
    h.platform.pathQueue.add(out);
    await h.openAppBarMenu();
    await h.tapText('Importar biblioteca');
    await h.waitFor(find.text('Reemplazar toda la biblioteca'));
    await h.tapText('Cancelar');
    expect(find.text('Libro nuevo'), findsOneWidget);

    // Confirmed restore: the library is back to the exported state.
    h.platform.pathQueue.add(out);
    await h.openAppBarMenu();
    await h.tapText('Importar biblioteca');
    await h.tapText('Aceptar');
    await h.waitFor(find.text('Biblioteca importada correctamente'));
    await h.waitFor(find.text('Libro'));
    expect(find.text('Libro nuevo'), findsNothing);
  });

  testWidgets(
      'app-platform: Change PDF folder / '
      'pdf-export: Cancel, Successful export, Export from the book page', (tester) async {
    final h = await AppHarness.start(tester);
    await seed(h);
    final pdfDir = await h.outputDir();

    // Change PDF folder, and it survives a restart.
    h.platform.directoryQueue.add(pdfDir);
    await h.openAppBarMenu();
    await h.tapText('Configuración');
    await h.tapText('Elegir carpeta');
    await h.waitFor(find.text(pdfDir));
    await h.restart();

    await h.tapText('Libro');
    await h.tapText('Cap');
    await h.tapText('Tortilla de patatas');

    // Cancel: no file is written.
    await h.openAppBarMenu();
    await h.tapText('Imprimir');
    await h.waitFor(find.text('Imprimir receta'));
    await h.tapText('Cancelar');
    expect(Directory(pdfDir).listSync(), isEmpty);
    expect(h.platform.openedPaths, isEmpty);

    // Print: saved in the chosen folder and handed to the OS to open.
    await h.openAppBarMenu();
    await h.tapText('Imprimir');
    await h.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Imprimir')));
    await h.waitFor(find.textContaining('PDF guardado en'));
    final recipePdf = p.join(pdfDir, 'Tortilla de patatas.pdf');
    expect(File(recipePdf).existsSync(), isTrue);
    expect(h.platform.openedPaths, [recipePdf]);

    // Book export: same folder, also opened.
    await h.back();
    await h.back();
    await h.back();
    await h.openCardMenu('Libro');
    await h.tapText('Exportar libro a PDF');
    await h.waitFor(find.textContaining('PDF guardado en'));
    final bookPdf = p.join(pdfDir, 'Libro.pdf');
    expect(File(bookPdf).existsSync(), isTrue);
    expect(h.platform.openedPaths.last, bookPdf);

    // Book export from the book's own page: written again and opened again.
    File(bookPdf).deleteSync();
    await h.tapText('Libro');
    await h.tapTooltip('Exportar libro a PDF');
    final end = DateTime.now().add(const Duration(seconds: 20));
    while (h.platform.openedPaths.length < 3 && DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(h.platform.openedPaths, hasLength(3));
    expect(h.platform.openedPaths.last, bookPdf);
    expect(File(bookPdf).existsSync(), isTrue);
  });

  testWidgets('recipe-search: Open a result', (tester) async {
    final h = await AppHarness.start(tester);
    await seed(h);

    await h.tapTooltip('Buscar');
    await h.enterText(find.byType(TextField), 'patatas');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await h.waitFor(find.text('Tortilla de patatas'));
    expect(find.textContaining('Libro › Cap'), findsOneWidget);

    await h.tapText('Tortilla de patatas');
    await h.waitFor(find.text('La de la abuela.'));
    expect(find.byTooltip('Editar'), findsOneWidget);
  });
}
