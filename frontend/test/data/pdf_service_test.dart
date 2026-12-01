// PDF acceptance tests (openspec/specs/pdf-export). PdfService writes
// uncompressed output here (compress: false), so page objects and the text
// drawn with the built-in Latin-1 fonts can be read straight from the file.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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

  /// Names of all fonts referenced by the document (`/BaseFont`).
  Set<String> get fontNames => RegExp(r'/BaseFont\s*/([A-Za-z0-9+_-]+)')
      .allMatches(raw)
      .map((m) => m.group(1)!)
      .toSet();

  /// Number of embedded TrueType font programs.
  int get embeddedFontCount => RegExp(r'/FontFile2').allMatches(raw).length;

  Map<String, String> get _objects => {
        for (final m in RegExp(r'(\d+) 0 obj(.*?)endobj', dotAll: true).allMatches(raw))
          m.group(1)!: m.group(2)!,
      };

  /// All text drawn with TJ/Tj, words joined by single spaces.
  ///
  /// Standard fonts write literal strings `(...)`; embedded TrueType fonts
  /// write hex glyph codes `<...>` (Identity-H), decoded here through the
  /// font's `ToUnicode` CMap. Font resource names (`/F12`) are unique per
  /// document in the `pdf` package, so one name-to-CMap table suffices.
  String get text {
    final objects = _objects;
    final cmapOf = <String, Map<int, int>>{}; // font resource name -> code -> rune
    for (final m in RegExp(r'/(F\d+)\s+(\d+) 0 R').allMatches(raw)) {
      final toUnicode =
          RegExp(r'/ToUnicode\s+(\d+) 0 R').firstMatch(objects[m.group(2)!] ?? '');
      if (toUnicode == null) continue;
      cmapOf[m.group(1)!] = {
        for (final pair in RegExp(r'<([0-9A-Fa-f]{4})> <([0-9A-Fa-f]{4,})>')
            .allMatches(objects[toUnicode.group(1)!] ?? ''))
          int.parse(pair.group(1)!, radix: 16): int.parse(pair.group(2)!, radix: 16),
      };
    }

    final words = <String>[];
    final token = RegExp(r'/(F\d+)\s+[\d.]+\s+Tf|<([0-9A-Fa-f]*)>|\(((?:\\.|[^\\)])*)\)');
    for (final body in objects.values) {
      // Only page content streams: skip CMaps and embedded font programs.
      if (!body.contains(' Tf') || body.contains('beginbfchar') || body.contains('/Length1')) {
        continue;
      }
      Map<int, int>? cmap;
      for (final m in token.allMatches(body)) {
        if (m.group(1) != null) {
          cmap = cmapOf[m.group(1)!];
        } else if (m.group(2) != null) {
          final hex = m.group(2)!;
          words.add(String.fromCharCodes([
            for (var i = 0; i + 4 <= hex.length; i += 4)
              cmap?[int.parse(hex.substring(i, i + 4), radix: 16)] ?? 0xFFFD,
          ]));
        } else {
          words.add(m.group(3)!.replaceAllMapped(RegExp(r'\\([0-7]{1,3}|.)'), (e) {
            final s = e.group(1)!;
            return RegExp(r'^[0-7]+$').hasMatch(s)
                ? String.fromCharCode(int.parse(s, radix: 8))
                : s;
          }));
        }
      }
    }
    return words.join(' ').replaceAll(RegExp(r' {2,}'), ' ');
  }
}

void main() {
  late TestDatabaseFixture fix;
  late PdfService pdf;
  late String outDir;

  setUp(() async {
    fix = await openTestDatabase();
    pdf = PdfService(fix.db, fix.imageStore, fix.repo, SettingsStore(fix.db),
        compress: false,
        // The bundled asset files, read from disk (no asset bundle in unit tests).
        fontLoader: (asset) async => ByteData.sublistView(await File(asset).readAsBytes()));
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

  /// Runs [body] and returns its result plus every line it printed; the `pdf`
  /// package prints "Unable to find a font to draw ..." for missing glyphs.
  Future<(T, List<String>)> capturePrints<T>(Future<T> Function() body) async {
    final printed = <String>[];
    final result = await runZoned(body,
        zoneSpecification: ZoneSpecification(print: (_, _, _, line) => printed.add(line)));
    return (result, printed.where((l) => l.contains('Unable to find a font')).toList());
  }

  test('pdf-export: Embedded typeface', () async {
    final book = await fix.repo.createBook(title: 'Libro', presentation: 'Presentación');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    final r = await fix.repo.createRecipe(ch.id, {'title': 'Tortilla', 'preparation': 'Batir.'});

    for (final path in [
      await pdf.buildRecipePdf(r.id, outputDir: outDir),
      await pdf.buildBookPdf(book.id, outputDir: outDir),
    ]) {
      final out = await read(path);
      expect(out.fontNames, isNotEmpty);
      expect(out.fontNames.every((n) => n.contains('Lora')), isTrue,
          reason: 'fonts used: ${out.fontNames}');
      expect(out.embeddedFontCount, greaterThanOrEqualTo(1));
    }
  });

  test('pdf-export: Typographic characters', () async {
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    const sentence = 'Dejar “al dente”, con su ‘toque’… y servir — caliente.';
    final r = await fix.repo.createRecipe(ch.id, {'title': 'Pasta', 'preparation': sentence});

    final (path, warnings) =
        await capturePrints(() => pdf.buildRecipePdf(r.id, outputDir: outDir));
    expect(warnings, isEmpty);
    expect((await read(path)).text, contains(sentence));
  });

  test('pdf-export: Bulleted lists', () async {
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    final r = await fix.repo.createRecipe(ch.id, {
      'title': 'Ensalada',
      'ingredients': {
        'servings': null,
        'groups': [
          {'title': null, 'items': ['2 tomates', '1 cebolla']},
        ],
      },
      'preparation': 'Pasos:\n\n- Lavar las verduras\n* Cortar en dados',
    });

    final (path, warnings) =
        await capturePrints(() => pdf.buildRecipePdf(r.id, outputDir: outDir));
    expect(warnings, isEmpty);
    final text = (await read(path)).text;
    for (final item in ['2 tomates', '1 cebolla', 'Lavar las verduras', 'Cortar en dados']) {
      expect(text, contains('• $item'));
    }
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
