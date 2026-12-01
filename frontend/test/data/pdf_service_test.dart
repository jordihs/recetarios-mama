// PDF acceptance tests (openspec/specs/pdf-export). PdfService writes
// uncompressed output here (compress: false), so page objects and the text
// drawn with the built-in Latin-1 fonts can be read straight from the file.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart' show TtfParser;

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

  /// Text of all pages in page order (unlike [text], which follows object
  /// order in the file); use it to check the order of content.
  String get orderedText => pages.map((p) => p.text).join(' ');

  /// Font resource name -> (code -> rune), from each font's ToUnicode CMap.
  Map<String, Map<int, int>> get _cmaps {
    final objects = _objects;
    return {
      for (final m in RegExp(r'/(F\d+)\s+(\d+) 0 R').allMatches(raw))
        if (RegExp(r'/ToUnicode\s+(\d+) 0 R').firstMatch(objects[m.group(2)!] ?? '')
            case final toUnicode?)
          m.group(1)!: {
            for (final pair in RegExp(r'<([0-9A-Fa-f]{4})> <([0-9A-Fa-f]{4,})>')
                .allMatches(objects[toUnicode.group(1)!] ?? ''))
              int.parse(pair.group(1)!, radix: 16): int.parse(pair.group(2)!, radix: 16),
          },
    };
  }

  /// Font resource name (`F12`) -> its `/BaseFont` (e.g. `Lora-Bold`).
  Map<String, String> get _baseFonts {
    final objects = _objects;
    return {
      for (final m in RegExp(r'/(F\d+)\s+(\d+) 0 R').allMatches(raw))
        if (RegExp(r'/BaseFont\s*/([A-Za-z0-9+_-]+)').firstMatch(objects[m.group(2)!] ?? '')
            case final base?)
          m.group(1)!: base.group(1)!,
    };
  }

  /// Pages in document order, each with its text runs (one per TJ/Tj) and
  /// images, positioned in page coordinates (points, origin bottom-left).
  ///
  /// A tiny content-stream interpreter: tracks the transformation matrix
  /// through q/Q/cm and the text position through BT/Td/Tm.
  List<_Page> get pages {
    final objects = _objects;
    final cmaps = _cmaps;
    final baseFonts = _baseFonts;
    final kids = RegExp(r'/Kids\s*\[([^\]]*)\]').firstMatch(raw)!.group(1)!;
    final token = RegExp(r'<([0-9A-Fa-f]*)>|\(((?:\\.|[^\\)])*)\)|\[|\]|/([A-Za-z0-9_.+-]+)'
        r'|(-?\d*\.?\d+)|([A-Za-z]+\*?|[\x27"])');
    final result = <_Page>[];
    for (final kid in RegExp(r'(\d+) 0 R').allMatches(kids)) {
      final page = _Page();
      // A page with nothing drawn on it has no content stream.
      final contents = RegExp(r'/Contents\s+(\d+) 0 R').firstMatch(objects[kid.group(1)!]!);
      final body = contents == null ? '' : objects[contents.group(1)!]!;
      var ctm = [1.0, 0.0, 0.0, 1.0, 0.0, 0.0];
      final stack = <List<double>>[];
      final nums = <double>[];
      var tx = 0.0, ty = 0.0;
      Map<int, int>? cmap;
      String? fontName;
      var font = '';
      var fontSize = 0.0;
      final strings = <String>[];
      List<double> mul(List<double> m, List<double> n) => [
            m[0] * n[0] + m[1] * n[2], m[0] * n[1] + m[1] * n[3], //
            m[2] * n[0] + m[3] * n[2], m[2] * n[1] + m[3] * n[3],
            m[4] * n[0] + m[5] * n[2] + n[4], m[4] * n[1] + m[5] * n[3] + n[5],
          ];
      for (final m in token.allMatches(body)) {
        if (m.group(1) != null) {
          final hex = m.group(1)!;
          strings.add(String.fromCharCodes([
            for (var i = 0; i + 4 <= hex.length; i += 4)
              cmap?[int.parse(hex.substring(i, i + 4), radix: 16)] ?? 0xFFFD,
          ]));
        } else if (m.group(2) != null) {
          strings.add(m.group(2)!);
        } else if (m.group(3) != null) {
          fontName = m.group(3);
        } else if (m.group(4) != null) {
          nums.add(double.parse(m.group(4)!));
        } else if (m.group(5) != null) {
          switch (m.group(5)) {
            case 'q':
              stack.add(ctm);
            case 'Q':
              ctm = stack.removeLast();
            case 'cm':
              ctm = mul(nums.sublist(nums.length - 6), ctm);
            case 'BT':
              tx = 0;
              ty = 0;
            case 'Td':
              tx += nums[nums.length - 2];
              ty += nums.last;
            case 'Tm':
              tx = nums[nums.length - 2];
              ty = nums.last;
            case 'Tf':
              cmap = cmaps[fontName];
              font = baseFonts[fontName] ?? '';
              fontSize = nums.last;
            case 'TJ' || 'Tj':
              page.runs.add(_Run(strings.join(), ctm[0] * tx + ctm[2] * ty + ctm[4],
                  ctm[1] * tx + ctm[3] * ty + ctm[5],
                  font: font, size: fontSize));
            case 'Do':
              if (fontName != null && fontName.startsWith('I')) {
                page.images.add(_Box(ctm[4], ctm[5], ctm[0], ctm[3]));
              }
          }
          nums.clear();
          if (m.group(5) != 'TJ' && m.group(5) != 'Tj') continue;
          strings.clear();
        }
      }
      result.add(page);
    }
    return result;
  }
}

class _Run {
  _Run(this.text, this.x, this.y, {this.font = '', this.size = 0});
  final String text;
  final double x, y;

  /// Base font name (e.g. `Lora-BoldItalic`) and size in points.
  final String font;
  final double size;
  @override
  String toString() => '"$text"@(${x.round()},${y.round()} $font ${size}pt)';
}

class _Box {
  _Box(this.x, this.y, this.width, this.height);
  final double x, y, width, height; // (x, y) = bottom-left corner
  @override
  String toString() => 'image@(${x.round()},${y.round()} ${width.round()}x${height.round()})';
}

class _Page {
  final runs = <_Run>[];
  final images = <_Box>[];

  /// Text of all runs on the page, joined by spaces.
  String get text => runs.map((r) => r.text).join(' ').replaceAll(RegExp(r' {2,}'), ' ');

  /// First run whose text contains [s] (runs are single words).
  _Run run(String s) => runs.firstWhere((r) => r.text.contains(s),
      orElse: () => throw StateError('"$s" not on page: $runs'));
}

void main() {
  late TestDatabaseFixture fix;
  late PdfService pdf;
  late String outDir;

  setUp(() async {
    fix = await openTestDatabase();
    pdf = PdfService(fix.imageStore, fix.repo, SettingsStore(fix.db),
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
      'image': hash, // the recipe's own photo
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

  test('pdf-export: Long preparation spans pages', () async {
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    const sentence = 'Remover la salsa con cuidado y dejar reposar unos minutos antes de seguir. ';
    // Several paragraphs that together exceed a page, as in real recipes…
    final paragraphs = [
      'Inicio. ${sentence * 4}',
      for (var i = 0; i < 25; i++) sentence * 4,
      'Final.',
    ].join('\n\n');
    // …and a single paragraph that alone is taller than a page.
    final single = 'Inicio. ${sentence * 120}Final.';

    for (final preparation in [paragraphs, single]) {
      final r = await fix.repo
          .createRecipe(ch.id, {'title': 'Lasaña', 'preparation': preparation});
      final out = await read(await pdf.buildRecipePdf(r.id, outputDir: outDir));
      expect(out.pageCount, greaterThanOrEqualTo(2));
      final text = out.orderedText;
      expect(text.indexOf('Inicio.'), greaterThan(text.indexOf('Lasaña')));
      expect(text.indexOf('Final.'), greaterThan(text.indexOf('Inicio.')));
    }
    // A book containing such a recipe exports too.
    final out = await read(await pdf.buildBookPdf(book.id, outputDir: outDir));
    expect(out.orderedText, contains('Final.'));
  });

  Map<String, dynamic> ingredients(List<String> items) => {
        'servings': null,
        'groups': [
          {'title': null, 'items': items},
        ],
      };

  test('pdf-export: Recipe photo beside the ingredients', () async {
    final hash = await pngHash();
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    final r = await fix.repo.createRecipe(ch.id, {
      'title': 'Tortilla',
      'image': hash,
      'ingredients': ingredients(['4 huevos', '2 patatas']),
      'preparation': 'Batir los huevos.',
    });

    final page = (await read(await pdf.buildRecipePdf(r.id, outputDir: outDir))).pages.first;
    expect(page.images, hasLength(1), reason: '${page.images}');
    final photo = page.images.single;
    const pageWidth = 595.28; // A4
    expect(photo.x, greaterThanOrEqualTo(pageWidth / 2), reason: 'photo in the right half');
    for (final beside in ['Tortilla', 'Ingredientes', 'patatas']) {
      final run = page.run(beside);
      expect(run.x, lessThan(photo.x), reason: '"$beside" left of the photo: $run, $photo');
      expect(run.y, greaterThan(photo.y), reason: '"$beside" beside, not below: $run, $photo');
    }
    final prep = page.run('Batir');
    expect(prep.y, lessThan(photo.y), reason: 'preparation below the photo: $prep, $photo');

    // A very long ingredient list next to a photo still lays out.
    final long = await fix.repo.createRecipe(ch.id, {
      'title': 'Cocido',
      'image': hash,
      'ingredients': ingredients([for (var i = 1; i <= 40; i++) 'Ingrediente $i']),
      'preparation': 'Cocer.',
    });
    final out = await read(await pdf.buildRecipePdf(long.id, outputDir: outDir));
    expect(out.pages.first.images, hasLength(1));
    expect(out.text, allOf(contains('Ingrediente 1 '), contains('Ingrediente 40'), contains('Cocer.')));
  });

  /// Each of [parts] occurs in [text], in this order.
  void expectInOrder(String text, List<String> parts) {
    var from = 0;
    for (final part in parts) {
      final at = text.indexOf(part, from);
      expect(at, isNot(-1), reason: '"$part" missing after position $from in: $text');
      from = at + part.length;
    }
  }

  test('pdf-export: Chapter without recipes', () async {
    final book = await fix.repo.createBook(title: 'Libro');
    final intro = await fix.repo.createChapter(book.id,
        title: 'Capitulo Inicial', presentation: 'Texto de bienvenida.');
    final sub =
        await fix.repo.createChapter(book.id, title: 'Sub Primero', parentChapterId: intro.id);
    await fix.repo.createRecipe(sub.id, {'title': 'Plato Primero', 'preparation': 'Paso.'});

    final out = await read(await pdf.buildBookPdf(book.id, outputDir: outDir));
    expectInOrder(out.orderedText, ['Capitulo Inicial', 'Texto de bienvenida.', 'Sub Primero', 'Plato Primero']);
  });

  test('pdf-export: Sub-chapters in screen order', () async {
    final book = await fix.repo.createBook(title: 'Libro');
    final root = await fix.repo.createChapter(book.id, title: 'Capitulo Raiz');
    // Created first, but the chapter's own recipes come after its sub-chapters.
    await fix.repo.createRecipe(root.id, {'title': 'Plato Raiz', 'preparation': 'Paso.'});
    final alfa = await fix.repo.createChapter(book.id, title: 'Sub Alfa', parentChapterId: root.id);
    await fix.repo.createRecipe(alfa.id, {'title': 'Plato Alfa', 'preparation': 'Paso.'});
    final gamma =
        await fix.repo.createChapter(book.id, title: 'Nido Gamma', parentChapterId: alfa.id);
    await fix.repo.createRecipe(gamma.id, {'title': 'Plato Gamma', 'preparation': 'Paso.'});
    final beta = await fix.repo.createChapter(book.id, title: 'Sub Beta', parentChapterId: root.id);
    await fix.repo.createRecipe(beta.id, {'title': 'Plato Beta', 'preparation': 'Paso.'});
    // Screen order of the sub-chapters and recipes, as the repository lists them.
    expect((await fix.repo.listChapters(book.id, parentChapterId: root.id)).map((c) => c.title),
        ['Sub Alfa', 'Sub Beta']);

    final out = await read(await pdf.buildBookPdf(book.id, outputDir: outDir));
    expectInOrder(out.orderedText, [
      'Capitulo Raiz',
      'Sub Alfa', 'Nido Gamma', 'Plato Gamma', 'Plato Alfa', //
      'Sub Beta', 'Plato Beta',
      'Plato Raiz',
    ]);
  });

  test('pdf-export: Chapter page content', () async {
    final hash = await pngHash();
    final book = await fix.repo.createBook(title: 'Libro');
    await fix.repo.createChapter(book.id,
        title: 'Capitulo Setas',
        coverImage: hash,
        presentation: '## Historia\n\nTexto de la historia.\n\n- Punto uno\n- Punto dos',
        note: 'Nota del capitulo');

    final out = await read(await pdf.buildBookPdf(book.id, outputDir: outDir));
    final page = out.pages.firstWhere((p) => p.text.contains('Capitulo Setas'));
    expect(page.images, hasLength(1), reason: 'chapter cover image');
    expect(page.text, isNot(contains('##')));
    expectInOrder(page.text,
        ['Capitulo Setas', 'Historia', 'Texto de la historia.', '• Punto uno', '• Punto dos']);
    expect(out.text, contains('Nota del capitulo'));
  });

  test('pdf-export: Book cover and presentation', () async {
    final hash = await pngHash();
    final book = await fix.repo.createBook(
        title: 'Libro de Setas',
        coverImage: hash,
        presentation: '## Bienvenida\n\nUn libro de recetas.');

    final pages = (await read(await pdf.buildBookPdf(book.id, outputDir: outDir))).pages;
    expect(pages.first.text, contains('Libro de Setas'));
    expect(pages.first.images, hasLength(1), reason: 'book cover image');
    expect(pages.first.text, isNot(contains('Un libro de recetas.')));
    expect(pages[1].text, allOf(contains('Bienvenida'), contains('Un libro de recetas.')));
    expect(pages[1].text, isNot(contains('##')));
  });

  test('pdf-export: Accented title', () async {
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    final r = await fix.repo.createRecipe(ch.id, {'title': 'Champiñones al ajillo'});

    final path = await pdf.buildRecipePdf(r.id, outputDir: outDir);
    expect(path, endsWith('Champiñones al ajillo.pdf'));
    expect((await read(path)).text, contains('Champiñones al ajillo'));
  });

  test('pdf-export: No blank pages', () async {
    // Recipes whose text ends at many different heights: some end within a
    // spacer's height of the bottom margin, where a trailing gap used to
    // spill onto a page of its own.
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    // Ingredient lines and paragraphs advance by different heights, so the
    // combinations end at finely spread heights across the page.
    for (var p = 25; p <= 31; p++) {
      for (var n = 0; n <= 30; n++) {
        final r = await fix.repo.createRecipe(ch.id, {
          'title': 'Receta $p-$n',
          'ingredients': ingredients([for (var i = 1; i <= n; i++) 'Ingrediente $i']),
          'preparation': [for (var i = 1; i <= p; i++) 'Paso $i.'].join('\n\n'),
        });
        final pages = (await read(await pdf.buildRecipePdf(r.id, outputDir: outDir))).pages;
        for (var i = 0; i < pages.length; i++) {
          expect(pages[i].runs.isNotEmpty || pages[i].images.isNotEmpty, isTrue,
              reason: 'Receta $p-$n: page ${i + 1} of ${pages.length} is blank');
        }
      }
    }
    final pages = (await read(await pdf.buildBookPdf(book.id, outputDir: outDir))).pages;
    expect(pages.where((p) => p.runs.isEmpty && p.images.isEmpty), isEmpty,
        reason: 'blank pages in the book');
  });

  // --- Tables -------------------------------------------------------------

  /// A distinct stored PNG per [n] (different sizes, so different hashes).
  Future<String> pngHashOf(int n) async {
    final png = img.encodePng(img.Image(width: 4 + n, height: 4 + n));
    return (await fix.imageStore.ingest(png))['hash'] as String;
  }

  Future<_Pdf> printPreparation(String preparation, {bool includeImages = true}) async {
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    final r = await fix.repo.createRecipe(ch.id, {'title': 'Receta', 'preparation': preparation});
    return read(await pdf.buildRecipePdf(r.id, includeImages: includeImages, outputDir: outDir));
  }

  void expectNoTableMarkdown(String text) {
    expect(text, isNot(contains('|')));
    expect(text, isNot(contains('---')));
    expect(text, isNot(contains('![')));
  }

  test('pdf-export: Text table', () async {
    final out = await printPreparation('Antes.\n\n'
        '| Tiempo | Setas |\n'
        '| --- | --- |\n'
        '| Diez | Rebozuelos |\n'
        '| Veinte | Boletus<br>Niscalos |\n\n'
        'Despues.');
    final page = out.pages.first;
    expectNoTableMarkdown(out.orderedText);
    expectInOrder(page.text,
        ['Antes.', 'Tiempo', 'Setas', 'Diez', 'Rebozuelos', 'Veinte', 'Boletus', 'Niscalos', 'Despues.']);
    // Cells of a row share a line; columns line up.
    expect(page.run('Diez').y, closeTo(page.run('Rebozuelos').y, 0.5));
    expect(page.run('Diez').x, closeTo(page.run('Veinte').x, 0.5));
    expect(page.run('Rebozuelos').x, greaterThan(page.run('Diez').x));
    // The <br> cell: two lines, same column.
    expect(page.run('Niscalos').x, closeTo(page.run('Boletus').x, 0.5));
    expect(page.run('Niscalos').y, lessThan(page.run('Boletus').y));
    // Header in bold.
    expect(page.run('Tiempo').font, contains('Lora-Bold'));
    expect(page.run('Diez').font, contains('Lora-Regular'));
  });

  test('pdf-export: Empty header row', () async {
    double gap(_Pdf out) => out.pages.first.run('cuadro.').y - out.pages.first.run('Uno').y;
    const body = '| --- | --- |\n| Uno | Dos |';
    final withHeader = await printPreparation('Antes del cuadro.\n\n| H1 | H2 |\n$body');
    final emptyHeader = await printPreparation('Antes del cuadro.\n\n|  |  |\n$body');
    expectNoTableMarkdown(emptyHeader.orderedText);
    expectNoTableMarkdown(withHeader.orderedText);
    // Without the empty header row, the first body row sits a full row higher.
    expect(gap(emptyHeader), lessThan(gap(withHeader) - 10),
        reason: 'empty header ${gap(emptyHeader)}, with header ${gap(withHeader)}');
  });

  test('pdf-export: Photo grid', () async {
    final h = [for (var i = 0; i < 3; i++) await pngHashOf(i)];
    final book = await fix.repo.createBook(title: 'Libro');
    await fix.repo.createChapter(book.id,
        title: 'Paellas',
        presentation: 'Pasos:\n\n'
            '|  |  |  |\n'
            '| --- | --- | --- |\n'
            '| ![Cortar verduras](image://${h[0]}) | ![Freir carne](image://${h[1]}) '
            '| ![Servir caliente](image://${h[2]}) |');

    final out = await read(await pdf.buildBookPdf(book.id, outputDir: outDir));
    final page = out.pages.firstWhere((p) => p.text.contains('Paellas'));
    expectNoTableMarkdown(out.orderedText);
    expect(page.images, hasLength(3), reason: '${page.images}');
    final imgs = page.images.toList()..sort((a, b) => a.x.compareTo(b.x));
    for (final i in [1, 2]) {
      expect(imgs[i].y + imgs[i].height, closeTo(imgs[0].y + imgs[0].height, 0.5),
          reason: 'same row (top-aligned): $imgs');
      expect(imgs[i].x, greaterThanOrEqualTo(imgs[i - 1].x + imgs[i - 1].width));
    }
    expectInOrder(page.text, ['Cortar', 'verduras', 'Freir', 'carne', 'Servir', 'caliente']);
    // Each caption sits under its image.
    expect(page.run('Freir').x, inInclusiveRange(imgs[1].x - 1, imgs[1].x + imgs[1].width));
    expect(page.run('Freir').y, lessThan(imgs[1].y));
  });

  test('pdf-export: Photo grid without images', () async {
    final h = [for (var i = 0; i < 2; i++) await pngHashOf(i)];
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    final r = await fix.repo.createRecipe(ch.id, {
      'title': 'Croquetas',
      'introduction': '|  |  |\n| --- | --- |\n'
          '| ![Hacer bechamel](image://${h[0]}) | ![Rebozar bolas](image://${h[1]}) |',
      'preparation': 'Freir.',
    });

    final out = await read(
        await pdf.buildRecipePdf(r.id, includeImages: false, outputDir: outDir));
    expect(out.imageCount, 0);
    expectNoTableMarkdown(out.orderedText);
    expectInOrder(out.orderedText, ['Hacer', 'bechamel', 'Rebozar', 'bolas', 'Freir.']);
    expect(out.orderedText, isNot(contains('image://')));
  });

  test('pdf-export: Long table spans pages', () async {
    final rows = [for (var i = 1; i <= 80; i++) '| Fila $i | Dato $i |'].join('\n');
    final out = await printPreparation('| Columna | Valor |\n| --- | --- |\n$rows\n\nFin.');
    expect(out.pageCount, greaterThanOrEqualTo(2));
    final text = out.orderedText;
    expectNoTableMarkdown(text);
    for (var i = 1; i <= 80; i++) {
      expect(RegExp('\\bFila $i\\b').allMatches(text), hasLength(1), reason: 'Fila $i');
    }
    expect(out.pages[1].text, contains('Fila'), reason: 'table continues on page 2');
    expect(text, contains('Fin.'));
  });

  test('pdf-export: Wide table', () async {
    // The widest table in the library ("PARTES DE LAS SETAS"), 11 columns.
    const words = [
      'Campanulado', 'C.acampanado', 'Conico', 'Convexo', 'Globuloso', 'Hemisferico', //
      'Ovoide', 'Ov.Acampanado', 'Embudado', 'Ondulado', 'Mamelonada',
    ];
    final out = await printPreparation(
        '${'|  ' * 11}|\n${'| --- ' * 11}|\n| ${words.join(' | ')} |');
    final page = out.pages.first;
    expectNoTableMarkdown(out.orderedText);
    final regular = TtfParser(ByteData.sublistView(
        File(PdfService.regularFontAsset).readAsBytesSync()));
    double widthOf(_Run run) => run.text.runes.fold(0.0, (w, c) {
          final glyph = regular.charToGlyphIndexMap[c];
          return w + (regular.glyphInfoMap[glyph]?.advanceWidth ?? 0.5) * run.size;
        });
    final runs = [for (final w in words) page.runs.firstWhere((r) => r.text == w,
        orElse: () => throw StateError('"$w" not whole on one line: ${page.runs}'))];
    const right = 595.28 - 40; // A4 width minus the right margin
    for (var i = 0; i < runs.length; i++) {
      expect(runs[i].y, closeTo(runs[0].y, 0.5), reason: 'one row: ${runs[i]}');
      final end = runs[i].x + widthOf(runs[i]);
      final limit = i + 1 < runs.length ? runs[i + 1].x : right;
      expect(end, lessThanOrEqualTo(limit), reason: '${runs[i]} overlaps what follows');
    }
    expect(runs.first.x, greaterThanOrEqualTo(40));
  });

  // --- Bold and italic ----------------------------------------------------

  test('pdf-export: Bold and italic in a paragraph', () async {
    final out = await printPreparation(
        '**Pasos para preparar** la pasta, *al dente* y ***muy caliente***; '
        'luego __servir__ con _gusto_.');
    final page = out.pages.first;
    expect(page.run('Pasos').font, endsWith('Lora-Bold'));
    expect(page.run('preparar').font, endsWith('Lora-Bold'));
    expect(page.run('pasta,').font, endsWith('Lora-Regular'));
    expect(page.run('dente').font, endsWith('Lora-Italic'));
    expect(page.run('muy').font, endsWith('Lora-BoldItalic'));
    expect(page.run('servir').font, endsWith('Lora-Bold'));
    expect(page.run('gusto').font, endsWith('Lora-Italic'));
    expect(out.orderedText, isNot(contains('*')));
    expect(out.orderedText, isNot(contains('_')));
    expect(out.fontNames.where((f) => f.endsWith('Lora-Italic') || f.endsWith('Lora-BoldItalic')),
        hasLength(2));
    expect(out.embeddedFontCount, greaterThanOrEqualTo(4));
  });

  test('pdf-export: Bold in list items and table cells', () async {
    final out = await printPreparation('- Lavar **bien** las setas\n\n'
        '| Paso | Nota |\n| --- | --- |\n| Uno | Muy **importante** |');
    final page = out.pages.first;
    expect(page.run('bien').font, endsWith('Lora-Bold'));
    expect(page.run('Lavar').font, endsWith('Lora-Regular'));
    expect(page.run('importante').font, endsWith('Lora-Bold'));
    expect(page.run('Muy').font, endsWith('Lora-Regular'));
    expect(out.orderedText, isNot(contains('*')));
    expect(out.orderedText, contains('• Lavar'));
  });

  test('pdf-export: Content using every editor format', () async {
    final hash = await pngHash();
    final book = await fix.repo.createBook(title: 'Libro');
    await fix.repo.createChapter(book.id,
        title: 'Capitulo Completo',
        presentation: '## Seccion\n\n### Subseccion\n\n'
            'Texto con **negrita** y _cursiva_.\n\n'
            '- Punto uno\n- Punto dos\n\n'
            '| A | B |\n| --- | --- |\n| Celda uno | Celda dos |\n\n'
            '![Foto final](image://$hash)');

    final out = await read(await pdf.buildBookPdf(book.id, outputDir: outDir));
    final page = out.pages.firstWhere((p) => p.text.contains('Capitulo Completo'));
    for (final marker in ['##', '**', '|', '---', '![', 'image://']) {
      expect(out.orderedText, isNot(contains(marker)), reason: marker);
    }
    expectInOrder(page.text, [
      'Seccion', 'Subseccion', 'negrita', 'cursiva', '• Punto uno', '• Punto dos', //
      'Celda', 'uno', 'Celda', 'dos', 'Foto', 'final',
    ]);
    expect(page.run('negrita').font, endsWith('Lora-Bold'));
    expect(page.run('cursiva').font, endsWith('Lora-Italic'));
    expect(page.images, hasLength(1));
  });
}
