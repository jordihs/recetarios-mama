// PDF acceptance tests (openspec/specs/pdf-export). PdfService writes
// uncompressed output here (compress: false), so page objects and the text
// drawn with the built-in Latin-1 fonts can be read straight from the file.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:recetarios/data/local/pdf_service.dart';
import 'package:recetarios/data/local/settings_store.dart';

import '../helpers/test_database.dart';

class _Pdf {
  _Pdf(this.raw);
  final String raw;

  int get pageCount => RegExp(r'/Type\s*/Page(?![a-zA-Z])').allMatches(raw).length;
  int get imageCount => RegExp(r'/Subtype\s*/Image').allMatches(raw).length;

  /// All text drawn with TJ/Tj, words joined by spaces.
  String get text {
    final words = <String>[];
    for (final m in RegExp(r'\(((?:\\.|[^\\)])*)\)').allMatches(raw)) {
      words.add(m.group(1)!.replaceAllMapped(RegExp(r'\\([0-7]{1,3}|.)'), (e) {
        final s = e.group(1)!;
        return RegExp(r'^[0-7]+$').hasMatch(s) ? String.fromCharCode(int.parse(s, radix: 8)) : s;
      }));
    }
    return words.join(' ');
  }
}

void main() {
  late TestDatabaseFixture fix;
  late PdfService pdf;
  late String outDir;

  setUp(() async {
    fix = await openTestDatabase();
    pdf = PdfService(fix.db, fix.imageStore, fix.repo, SettingsStore(fix.db), compress: false);
    outDir = (await Directory.systemTemp.createTemp('recetarios_pdf_')).path;
  });
  tearDown(() async {
    await fix.dispose();
    await Directory(outDir).delete(recursive: true);
  });

  Future<_Pdf> read(String path) async => _Pdf(latin1.decode(await File(path).readAsBytes()));

  Future<String> pngHash() async {
    final png = img.encodePng(img.Image(width: 4, height: 4));
    return (await fix.imageStore.ingest(png))['hash'] as String;
  }

  test('pdf-export: Skip images', () async {
    final hash = await pngHash();
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    final r = await fix.repo.createRecipe(ch.id, {
      'title': 'Tortilla',
      'introduction': 'Una foto:\n\n![Plato](image://$hash)',
      'preparation': 'Batir los huevos.',
    });

    final withImages = await read(await pdf.buildRecipePdf(r.id, outputDir: outDir));
    expect(withImages.imageCount, greaterThan(0));

    final noImages =
        await read(await pdf.buildRecipePdf(r.id, includeImages: false, outputDir: outDir));
    expect(noImages.imageCount, 0);
    expect(noImages.text, contains('Batir los huevos.'));
  });

  test('pdf-export: Print a recipe (skip introduction)', () async {
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    final r = await fix.repo.createRecipe(ch.id, {
      'title': 'Tortilla',
      'introduction': 'Receta de la abuela.',
      'preparation': 'Batir los huevos.',
    });

    final full = await read(await pdf.buildRecipePdf(r.id, outputDir: outDir));
    expect(full.text, contains('Receta de la abuela.'));

    final noIntro = await read(
        await pdf.buildRecipePdf(r.id, includeIntroduction: false, outputDir: outDir));
    expect(noIntro.text, isNot(contains('Receta de la abuela.')));
    expect(noIntro.text, contains('Batir los huevos.'));
  });

  test('pdf-export: Recipes start on new pages', () async {
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    for (final t in ['Uno', 'Dos', 'Tres']) {
      await fix.repo.createRecipe(ch.id, {'title': t, 'preparation': 'Paso.'});
    }

    final out = await read(await pdf.buildBookPdf(book.id, outputDir: outDir));
    // Cover + chapter title page + one page per (short) recipe.
    expect(out.pageCount, 5);
  });

  test('pdf-export: Accented title', () async {
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    final r = await fix.repo.createRecipe(ch.id, {'title': 'Champiñones al ajillo'});

    final path = await pdf.buildRecipePdf(r.id, outputDir: outDir);
    expect(path, endsWith('Champiñones al ajillo.pdf'));
    expect((await read(path)).text, contains('Champiñones al ajillo'));
  });
}
