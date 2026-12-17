// End-to-end: app-platform "Opening a file runs its import" on the real app.
// The OS hand-over (double-click, "Open with") is faked; the file is real.
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'harness.dart';

void main() {
  testWidgets('app-platform: Double-click a book file (file handed over by the OS)',
      (tester) async {
    final h = await AppHarness.start(tester);
    final cocina = await h.repo.createBook(title: 'Cocina');
    final arroces = await h.repo.createChapter(cocina.id, title: 'Arroces');
    await h.repo.createRecipe(arroces.id, {'title': 'Paella', 'preparation': 'Sofreír.'});
    await h.restart();

    final out = p.join(await h.outputDir(), 'Cocina.libro');
    h.platform.exportPathQueue.add(out);
    await h.openCardMenu('Cocina');
    await h.tapText('Exportar libro (.libro)');
    await h.waitFor(find.textContaining('Libro exportado en'));

    // The OS hands the file over while the app is open.
    h.platform.deliverOpened([out]);
    await h.waitFor(find.text('Ya tienes el libro «Cocina»'));
    await h.tapText('Conservar ambos');
    await h.waitFor(find.text('Libro importado'));

    expect((await h.repo.listBooks()).map((b) => b.title), ['Cocina', 'Cocina']);
    expect(h.platform.deletedCopies, [out]);
  });
}
