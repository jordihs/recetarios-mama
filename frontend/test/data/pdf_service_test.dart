// PDF acceptance tests (openspec/specs/pdf-export). PdfService writes
// uncompressed output here (compress: false), so page objects and the text
// drawn with the built-in Latin-1 fonts can be read straight from the file.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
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
  Set<String> get fontNames =>
      RegExp(r'/BaseFont\s*/([A-Za-z0-9+_-]+)').allMatches(raw).map((m) => m.group(1)!).toSet();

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
      final toUnicode = RegExp(r'/ToUnicode\s+(\d+) 0 R').firstMatch(objects[m.group(2)!] ?? '');
      if (toUnicode == null) continue;
      cmapOf[m.group(1)!] = {
        for (final pair in RegExp(
          r'<([0-9A-Fa-f]{4})> <([0-9A-Fa-f]{4,})>',
        ).allMatches(objects[toUnicode.group(1)!] ?? ''))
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
          words.add(
            String.fromCharCodes([
              for (var i = 0; i + 4 <= hex.length; i += 4)
                cmap?[int.parse(hex.substring(i, i + 4), radix: 16)] ?? 0xFFFD,
            ]),
          );
        } else {
          words.add(
            m.group(3)!.replaceAllMapped(RegExp(r'\\([0-7]{1,3}|.)'), (e) {
              final s = e.group(1)!;
              return RegExp(r'^[0-7]+$').hasMatch(s)
                  ? String.fromCharCode(int.parse(s, radix: 8))
                  : s;
            }),
          );
        }
      }
    }
    return words.join(' ').replaceAll(RegExp(r' {2,}'), ' ');
  }

  /// Text of the content pages in page order (unlike [text], which follows
  /// object order in the file); use it to check the order of content. The
  /// book index (which repeats every title) and page numbers are left out.
  String get orderedText => contentPages.map((p) => p.text).join(' ');

  /// Pages other than the book index's (index pages are the ones holding
  /// links).
  List<_Page> get contentPages => pages.where((p) => p.links.isEmpty).toList();

  /// Decodes a PDF literal string body: backslash escapes and octal codes.
  static String _literal(String s) => s.replaceAllMapped(RegExp(r'\\([0-7]{1,3}|.)'), (e) {
    final c = e.group(1)!;
    return RegExp(r'^[0-7]+$').hasMatch(c) ? String.fromCharCode(int.parse(c, radix: 8)) : c;
  });

  /// Decodes a PDF string token: `(literal)` or `<hex>` (UTF-16BE when it
  /// starts with the FEFF byte-order mark).
  static String _pdfString(String token) {
    if (token.startsWith('(')) return _literal(token.substring(1, token.length - 1));
    final hex = token.substring(1, token.length - 1);
    final bytes = [
      for (var i = 0; i + 2 <= hex.length; i += 2) int.parse(hex.substring(i, i + 2), radix: 16),
    ];
    if (bytes.length >= 2 && bytes[0] == 0xFE && bytes[1] == 0xFF) {
      return String.fromCharCodes([
        for (var i = 2; i + 1 < bytes.length; i += 2) bytes[i] << 8 | bytes[i + 1],
      ]);
    }
    return String.fromCharCodes(bytes);
  }

  /// Page object id -> page index (0-based), in document order.
  Map<String, int> get _pageIndexOfObject {
    final kids = RegExp(r'/Kids\s*\[([^\]]*)\]').firstMatch(raw)!.group(1)!;
    final ids = RegExp(r'(\d+) 0 R').allMatches(kids).map((m) => m.group(1)!).toList();
    return {for (var i = 0; i < ids.length; i++) ids[i]: i};
  }

  /// Named destination -> page index.
  Map<String, int> get namedDests {
    final pageOf = _pageIndexOfObject;
    return {
      for (final m in RegExp(r'\(((?:\\.|[^\\)])*)\)\s*<<\s*/D\s*\[\s*(\d+) 0 R').allMatches(raw))
        _literal(m.group(1)!): ?pageOf[m.group(2)!],
    };
  }

  /// The document outline (sidebar bookmarks), depth-first.
  List<_OutlineItem> get outline {
    final objects = _objects;
    final rootRef = RegExp(r'/Outlines\s+(\d+) 0 R').firstMatch(raw);
    if (rootRef == null) return [];
    final items = <_OutlineItem>[];
    void walk(String? id, int depth) {
      while (id != null) {
        final body = objects[id]!;
        final title = RegExp(
          r'/Title\s*(\((?:\\.|[^\\)])*\)|<[0-9A-Fa-f]*>)',
        ).firstMatch(body)!.group(1)!;
        items.add(
          _OutlineItem(
            _pdfString(title),
            depth,
            _literal(RegExp(r'/Dest\s*\(((?:\\.|[^\\)])*)\)').firstMatch(body)?.group(1) ?? ''),
            int.tryParse(RegExp(r'/Count\s+(-?\d+)').firstMatch(body)?.group(1) ?? '') ?? 0,
          ),
        );
        walk(RegExp(r'/First\s+(\d+) 0 R').firstMatch(body)?.group(1), depth + 1);
        id = RegExp(r'/Next\s+(\d+) 0 R').firstMatch(body)?.group(1);
      }
    }

    walk(RegExp(r'/First\s+(\d+) 0 R').firstMatch(objects[rootRef.group(1)!]!)?.group(1), 0);
    return items;
  }

  /// `/Count` of the outline root (positive: top level shown).
  int get outlineRootCount {
    final rootRef = RegExp(r'/Outlines\s+(\d+) 0 R').firstMatch(raw)!;
    return int.parse(
      RegExp(r'/Count\s+(-?\d+)').firstMatch(_objects[rootRef.group(1)!]!)!.group(1)!,
    );
  }

  /// Font resource name -> (code -> rune), from each font's ToUnicode CMap.
  Map<String, Map<int, int>> get _cmaps {
    final objects = _objects;
    return {
      for (final m in RegExp(r'/(F\d+)\s+(\d+) 0 R').allMatches(raw))
        if (RegExp(r'/ToUnicode\s+(\d+) 0 R').firstMatch(objects[m.group(2)!] ?? '')
            case final toUnicode?)
          m.group(1)!: {
            for (final pair in RegExp(
              r'<([0-9A-Fa-f]{4})> <([0-9A-Fa-f]{4,})>',
            ).allMatches(objects[toUnicode.group(1)!] ?? ''))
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
    final token = RegExp(
      r'<([0-9A-Fa-f]*)>|\(((?:\\.|[^\\)])*)\)|\[|\]|/([A-Za-z0-9_.+-]+)'
      r'|(-?\d*\.?\d+)|([A-Za-z]+\*?|[\x27"])',
    );
    final result = <_Page>[];
    for (final kid in RegExp(r'(\d+) 0 R').allMatches(kids)) {
      final page = _Page();
      final annots = RegExp(r'/Annots\s*\[([^\]]*)\]').firstMatch(objects[kid.group(1)!]!);
      for (final ref in RegExp(r'(\d+) 0 R').allMatches(annots?.group(1) ?? '')) {
        final annot = objects[ref.group(1)!]!;
        final dest = RegExp(r'/D\s*\(((?:\\.|[^\\)])*)\)').firstMatch(annot);
        final rect = RegExp(r'/Rect\s*\[([^\]]*)\]').firstMatch(annot);
        if (!annot.contains('/Link') || dest == null || rect == null) continue;
        final r = rect.group(1)!.trim().split(RegExp(r'\s+')).map(double.parse).toList();
        page.links.add(_Link(_literal(dest.group(1)!), r[1], r[3]));
      }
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
      var dashed = false;
      var moveX = 0.0, moveY = 0.0;
      List<double> mul(List<double> m, List<double> n) => [
        m[0] * n[0] + m[1] * n[2], m[0] * n[1] + m[1] * n[3], //
        m[2] * n[0] + m[3] * n[2], m[2] * n[1] + m[3] * n[3],
        m[4] * n[0] + m[5] * n[2] + n[4], m[4] * n[1] + m[5] * n[3] + n[5],
      ];
      for (final m in token.allMatches(body)) {
        if (m.group(1) != null) {
          final hex = m.group(1)!;
          strings.add(
            String.fromCharCodes([
              for (var i = 0; i + 4 <= hex.length; i += 4)
                cmap?[int.parse(hex.substring(i, i + 4), radix: 16)] ?? 0xFFFD,
            ]),
          );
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
              page.runs.add(
                _Run(
                  strings.join(),
                  ctm[0] * tx + ctm[2] * ty + ctm[4],
                  ctm[1] * tx + ctm[3] * ty + ctm[5],
                  font: font,
                  size: fontSize,
                ),
              );
            case 'd':
              // `[on off] phase d` sets a dash pattern; `[] 0 d` clears it.
              dashed = nums.length >= 3;
            case 'm':
              moveX = ctm[0] * nums[nums.length - 2] + ctm[2] * nums.last + ctm[4];
              moveY = ctm[1] * nums[nums.length - 2] + ctm[3] * nums.last + ctm[5];
            case 'l':
              if (dashed) {
                final x = ctm[0] * nums[nums.length - 2] + ctm[2] * nums.last + ctm[4];
                final y = ctm[1] * nums[nums.length - 2] + ctm[3] * nums.last + ctm[5];
                page.dots.add((x1: math.min(moveX, x), x2: math.max(moveX, x), y: (moveY + y) / 2));
              }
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

class _Link {
  _Link(this.dest, this.bottom, this.top);
  final String dest;
  final double bottom, top;
}

class _OutlineItem {
  _OutlineItem(this.title, this.depth, this.dest, this.count);
  final String title;
  final int depth;
  final String dest;

  /// Negative: closed (collapsed) with that many descendants.
  final int count;
  @override
  String toString() => '${'  ' * depth}$title -> $dest ($count)';
}

class _Page {
  final runs = <_Run>[];
  final images = <_Box>[];
  final links = <_Link>[];

  /// Dotted (dashed) line segments drawn on the page.
  final dots = <({double x1, double x2, double y})>[];

  /// A page-number footer run: digits only, 9 pt, centred at the bottom
  /// (body text is 12 pt and never matches all four).
  static bool isFooter(_Run r) =>
      r.y < 70 && r.size == 9 && r.x > 250 && r.x < 345 && RegExp(r'^\d+$').hasMatch(r.text.trim());

  /// Runs of the page's content, without the page-number footer.
  List<_Run> get bodyRuns => runs.where((r) => !isFooter(r)).toList();

  /// Text of the page's content runs, joined by spaces (no page number).
  String get text => bodyRuns.map((r) => r.text).join(' ').replaceAll(RegExp(r' {2,}'), ' ');

  /// The page-number footer run, if any.
  _Run? get footer => runs.where(isFooter).firstOrNull;

  /// First run whose text contains [s] (runs are single words).
  _Run run(String s) => runs.firstWhere(
    (r) => r.text.contains(s),
    orElse: () => throw StateError('"$s" not on page: $runs'),
  );
}

void main() {
  late TestDatabaseFixture fix;
  late PdfService pdf;
  late String outDir;

  setUp(() async {
    fix = await openTestDatabase();
    pdf = PdfService(
      fix.imageStore,
      fix.repo,
      SettingsStore(fix.db),
      compress: false,
      // The bundled asset files, read from disk (no asset bundle in unit tests).
      fontLoader: (asset) async => ByteData.sublistView(await File(asset).readAsBytes()),
    );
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

    final noImages = await read(
      await pdf.buildRecipePdf(r.id, includeImages: false, outputDir: outDir),
    );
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
      await pdf.buildRecipePdf(r.id, includeIntroduction: false, outputDir: outDir),
    );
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
    // Cover + chapter title page + one page per (short) recipe, plus the
    // book index; each recipe's page starts with its title.
    expect(out.pageCount, 6);
    final content = out.contentPages;
    expect(content, hasLength(5));
    expect(content.sublist(2).map((p) => p.bodyRuns.first.text.trim()), ['Uno', 'Dos', 'Tres']);
  });

  /// Runs [body] and returns its result plus every line it printed; the `pdf`
  /// package prints "Unable to find a font to draw ..." for missing glyphs.
  Future<(T, List<String>)> capturePrints<T>(Future<T> Function() body) async {
    final printed = <String>[];
    final result = await runZoned(
      body,
      zoneSpecification: ZoneSpecification(print: (_, _, _, line) => printed.add(line)),
    );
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
      expect(
        out.fontNames.every((n) => n.contains('Lora')),
        isTrue,
        reason: 'fonts used: ${out.fontNames}',
      );
      expect(out.embeddedFontCount, greaterThanOrEqualTo(1));
    }
  });

  test('pdf-export: Typographic characters', () async {
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    const sentence = 'Dejar “al dente”, con su ‘toque’… y servir — caliente.';
    final r = await fix.repo.createRecipe(ch.id, {'title': 'Pasta', 'preparation': sentence});

    final (path, warnings) = await capturePrints(() => pdf.buildRecipePdf(r.id, outputDir: outDir));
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
          {
            'title': null,
            'items': ['2 tomates', '1 cebolla'],
          },
        ],
      },
      'preparation': 'Pasos:\n\n- Lavar las verduras\n* Cortar en dados',
    });

    final (path, warnings) = await capturePrints(() => pdf.buildRecipePdf(r.id, outputDir: outDir));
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
      final r = await fix.repo.createRecipe(ch.id, {'title': 'Lasaña', 'preparation': preparation});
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
    expect(
      out.text,
      allOf(contains('Ingrediente 1 '), contains('Ingrediente 40'), contains('Cocer.')),
    );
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
    final intro = await fix.repo.createChapter(
      book.id,
      title: 'Capitulo Inicial',
      presentation: 'Texto de bienvenida.',
    );
    final sub = await fix.repo.createChapter(
      book.id,
      title: 'Sub Primero',
      parentChapterId: intro.id,
    );
    await fix.repo.createRecipe(sub.id, {'title': 'Plato Primero', 'preparation': 'Paso.'});

    final out = await read(await pdf.buildBookPdf(book.id, outputDir: outDir));
    expectInOrder(out.orderedText, [
      'Capitulo Inicial',
      'Texto de bienvenida.',
      'Sub Primero',
      'Plato Primero',
    ]);
  });

  test('pdf-export: Sub-chapters in screen order', () async {
    final book = await fix.repo.createBook(title: 'Libro');
    final root = await fix.repo.createChapter(book.id, title: 'Capitulo Raiz');
    // Created first, but the chapter's own recipes come after its sub-chapters.
    await fix.repo.createRecipe(root.id, {'title': 'Plato Raiz', 'preparation': 'Paso.'});
    final alfa = await fix.repo.createChapter(book.id, title: 'Sub Alfa', parentChapterId: root.id);
    await fix.repo.createRecipe(alfa.id, {'title': 'Plato Alfa', 'preparation': 'Paso.'});
    final gamma = await fix.repo.createChapter(
      book.id,
      title: 'Nido Gamma',
      parentChapterId: alfa.id,
    );
    await fix.repo.createRecipe(gamma.id, {'title': 'Plato Gamma', 'preparation': 'Paso.'});
    final beta = await fix.repo.createChapter(book.id, title: 'Sub Beta', parentChapterId: root.id);
    await fix.repo.createRecipe(beta.id, {'title': 'Plato Beta', 'preparation': 'Paso.'});
    // Screen order of the sub-chapters and recipes, as the repository lists them.
    expect((await fix.repo.listChapters(book.id, parentChapterId: root.id)).map((c) => c.title), [
      'Sub Alfa',
      'Sub Beta',
    ]);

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
    await fix.repo.createChapter(
      book.id,
      title: 'Capitulo Setas',
      coverImage: hash,
      presentation: '## Historia\n\nTexto de la historia.\n\n- Punto uno\n- Punto dos',
      note: 'Nota del capitulo',
    );

    final out = await read(await pdf.buildBookPdf(book.id, outputDir: outDir));
    final page = out.contentPages.firstWhere((p) => p.text.contains('Capitulo Setas'));
    expect(page.images, hasLength(1), reason: 'chapter cover image');
    expect(page.text, isNot(contains('##')));
    expectInOrder(page.text, [
      'Capitulo Setas',
      'Historia',
      'Texto de la historia.',
      '• Punto uno',
      '• Punto dos',
    ]);
    expect(out.text, contains('Nota del capitulo'));
  });

  test('pdf-export: Book cover and presentation', () async {
    final hash = await pngHash();
    final book = await fix.repo.createBook(
      title: 'Libro de Setas',
      coverImage: hash,
      presentation: '## Bienvenida\n\nUn libro de recetas.',
    );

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
          expect(
            pages[i].runs.isNotEmpty || pages[i].images.isNotEmpty,
            isTrue,
            reason: 'Receta $p-$n: page ${i + 1} of ${pages.length} is blank',
          );
        }
      }
    }
    // A page holding only its page number is blank too.
    final pages = (await read(await pdf.buildBookPdf(book.id, outputDir: outDir))).pages;
    expect(
      pages.where((p) => p.bodyRuns.isEmpty && p.images.isEmpty),
      isEmpty,
      reason: 'blank pages in the book',
    );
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
    final out = await printPreparation(
      'Antes.\n\n'
      '| Tiempo | Setas |\n'
      '| --- | --- |\n'
      '| Diez | Rebozuelos |\n'
      '| Veinte | Boletus<br>Niscalos |\n\n'
      'Despues.',
    );
    final page = out.pages.first;
    expectNoTableMarkdown(out.orderedText);
    expectInOrder(page.text, [
      'Antes.',
      'Tiempo',
      'Setas',
      'Diez',
      'Rebozuelos',
      'Veinte',
      'Boletus',
      'Niscalos',
      'Despues.',
    ]);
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
    expect(
      gap(emptyHeader),
      lessThan(gap(withHeader) - 10),
      reason: 'empty header ${gap(emptyHeader)}, with header ${gap(withHeader)}',
    );
  });

  test('pdf-export: Photo grid', () async {
    final h = [for (var i = 0; i < 3; i++) await pngHashOf(i)];
    final book = await fix.repo.createBook(title: 'Libro');
    await fix.repo.createChapter(
      book.id,
      title: 'Paellas',
      presentation:
          'Pasos:\n\n'
          '|  |  |  |\n'
          '| --- | --- | --- |\n'
          '| ![Cortar verduras](image://${h[0]}) | ![Freir carne](image://${h[1]}) '
          '| ![Servir caliente](image://${h[2]}) |',
    );

    final out = await read(await pdf.buildBookPdf(book.id, outputDir: outDir));
    final page = out.contentPages.firstWhere((p) => p.text.contains('Paellas'));
    expectNoTableMarkdown(out.orderedText);
    expect(page.images, hasLength(3), reason: '${page.images}');
    final imgs = page.images.toList()..sort((a, b) => a.x.compareTo(b.x));
    for (final i in [1, 2]) {
      expect(
        imgs[i].y + imgs[i].height,
        closeTo(imgs[0].y + imgs[0].height, 0.5),
        reason: 'same row (top-aligned): $imgs',
      );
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
      'introduction':
          '|  |  |\n| --- | --- |\n'
          '| ![Hacer bechamel](image://${h[0]}) | ![Rebozar bolas](image://${h[1]}) |',
      'preparation': 'Freir.',
    });

    final out = await read(await pdf.buildRecipePdf(r.id, includeImages: false, outputDir: outDir));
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
      '${'|  ' * 11}|\n${'| --- ' * 11}|\n| ${words.join(' | ')} |',
    );
    final page = out.pages.first;
    expectNoTableMarkdown(out.orderedText);
    final regular = TtfParser(
      ByteData.sublistView(File(PdfService.regularFontAsset).readAsBytesSync()),
    );
    double widthOf(_Run run) => run.text.runes.fold(0.0, (w, c) {
      final glyph = regular.charToGlyphIndexMap[c];
      return w + (regular.glyphInfoMap[glyph]?.advanceWidth ?? 0.5) * run.size;
    });
    final runs = [
      for (final w in words)
        page.runs.firstWhere(
          (r) => r.text == w,
          orElse: () => throw StateError('"$w" not whole on one line: ${page.runs}'),
        ),
    ];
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
      'luego __servir__ con _gusto_.',
    );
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
    expect(
      out.fontNames.where((f) => f.endsWith('Lora-Italic') || f.endsWith('Lora-BoldItalic')),
      hasLength(2),
    );
    expect(out.embeddedFontCount, greaterThanOrEqualTo(4));
  });

  test('pdf-export: Bold in list items and table cells', () async {
    final out = await printPreparation(
      '- Lavar **bien** las setas\n\n'
      '| Paso | Nota |\n| --- | --- |\n| Uno | Muy **importante** |',
    );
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
    await fix.repo.createChapter(
      book.id,
      title: 'Capitulo Completo',
      presentation:
          '## Seccion\n\n### Subseccion\n\n'
          'Texto con **negrita** y _cursiva_.\n\n'
          '- Punto uno\n- Punto dos\n\n'
          '| A | B |\n| --- | --- |\n| Celda uno | Celda dos |\n\n'
          '![Foto final](image://$hash)',
    );

    final out = await read(await pdf.buildBookPdf(book.id, outputDir: outDir));
    final page = out.contentPages.firstWhere((p) => p.text.contains('Capitulo Completo'));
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

  // --- Book index, outline and page numbers --------------------------------

  /// Setas (title-only page) > Boletus > Boletus a la plancha (two pages
  /// long); Setas > Setas al ajillo; Postres > Flan.
  Future<String> indexedBook() async {
    final book = await fix.repo.createBook(title: 'Libro', presentation: 'Presentacion del libro.');
    final setas = await fix.repo.createChapter(book.id, title: 'Setas');
    final boletus = await fix.repo.createChapter(
      book.id,
      title: 'Boletus',
      parentChapterId: setas.id,
    );
    await fix.repo.createRecipe(boletus.id, {
      'title': 'Boletus a la plancha',
      'preparation': [for (var i = 1; i <= 80; i++) 'Paso $i del boletus.'].join('\n\n'),
    });
    await fix.repo.createRecipe(setas.id, {'title': 'Setas al ajillo', 'preparation': 'Freir.'});
    final postres = await fix.repo.createChapter(book.id, title: 'Postres');
    await fix.repo.createRecipe(postres.id, {'title': 'Flan', 'preparation': 'Cuajar.'});
    return book.id;
  }

  /// The index's entries in order: title (a wrapped title's lines joined),
  /// page number, x of the title, and the page holding the entry with the
  /// runs of its last line.
  List<({String title, int page, double x, _Page on, List<_Run> lastLine})> indexLines(
    _Pdf out,
  ) {
    final lines = <({String title, int page, double x, _Page on, List<_Run> lastLine})>[];
    for (final page in out.pages.where((p) => p.links.isNotEmpty)) {
      final byLine = <int, List<_Run>>{};
      for (final r in page.bodyRuns) {
        if (r.text.trim() == 'Índice') continue;
        byLine.putIfAbsent(r.y.round(), () => []).add(r);
      }
      final pending = <String>[];
      double? firstX;
      for (final y in byLine.keys.toList()..sort((a, b) => b.compareTo(a))) {
        final runs = byLine[y]!..sort((a, b) => a.x.compareTo(b.x));
        firstX ??= runs.first.x;
        if (!RegExp(r'^\d+$').hasMatch(runs.last.text.trim())) {
          pending.addAll(runs.map((r) => r.text.trim())); // a wrapped title's first lines
          continue;
        }
        lines.add((
          title: [...pending, ...runs.sublist(0, runs.length - 1).map((r) => r.text.trim())]
              .join(' '),
          page: int.parse(runs.last.text.trim()),
          x: firstX,
          on: page,
          lastLine: runs,
        ));
        pending.clear();
        firstX = null;
      }
    }
    return lines;
  }

  /// Whether the page's content starts with [title].
  bool startsWith(_Page page, String title) => page.text.trim().startsWith(title);

  test('pdf-export: Index with page numbers', () async {
    final out = await read(await pdf.buildBookPdf(await indexedBook(), outputDir: outDir));
    final pages = out.pages;

    expect(pages[1].text, contains('Presentacion del libro.'));
    expect(startsWith(pages[2], 'Índice'), isTrue, reason: 'index starts on a new page');

    final lines = indexLines(out);
    expect(lines.map((l) => l.title), [
      'Setas',
      'Boletus',
      'Boletus a la plancha',
      'Setas al ajillo',
      'Postres',
      'Flan',
    ]);
    for (final l in lines) {
      expect(
        startsWith(pages[l.page - 1], l.title),
        isTrue,
        reason: '"${l.title}" listed on page ${l.page}: ${pages[l.page - 1].text}',
      );
    }
    final byTitle = {for (final l in lines) l.title: l};
    expect(
      byTitle['Setas al ajillo']!.page - byTitle['Boletus a la plancha']!.page,
      greaterThan(1),
      reason: 'the long recipe takes more than one page',
    );

    // Page numbers sit at the right margin (content ends at x = 555),
    // whatever the title's length or indentation.
    final numberXs = [
      for (final page in out.pages.where((p) => p.links.isNotEmpty))
        for (final r in page.bodyRuns)
          if (RegExp(r'^\d+$').hasMatch(r.text.trim())) r.x,
    ];
    expect(numberXs, hasLength(lines.length));
    for (final nx in numberXs) {
      expect(nx, inInclusiveRange(530, 555), reason: 'page number at x=$nx');
    }

    double x(String t) => byTitle[t]!.x;
    expect(x('Boletus'), greaterThan(x('Setas')));
    expect(x('Boletus a la plancha'), greaterThan(x('Boletus')));
    expect(x('Setas al ajillo'), closeTo(x('Boletus'), 0.5));
    expect(x('Postres'), closeTo(x('Setas'), 0.5));
    expect(x('Flan'), closeTo(x('Boletus'), 0.5));
  });

  test('pdf-export: Index with page numbers (dot leaders, wrapped titles)', () async {
    const long = 'Un titulo de receta muy largo que no cabe en una sola linea del indice '
        'y tiene que partirse en dos';
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Conservas');
    for (final t in ['Escabeche', long, 'Boletus al aceite de oliva']) {
      await fix.repo.createRecipe(ch.id, {'title': t, 'preparation': 'Paso.'});
    }
    final out = await read(await pdf.buildBookPdf(book.id, outputDir: outDir));

    final lines = indexLines(out);
    expect(lines.map((l) => l.title), ['Conservas', 'Escabeche', long, 'Boletus al aceite de oliva']);
    final wrapped = lines[2];
    expect(wrapped.lastLine.length - 1, lessThan(long.split(' ').length),
        reason: 'the long title wraps onto more than one line');

    // Every entry, wrapped or not, has a dot leader on its last line, from
    // after its last word to before its page number.
    for (final l in lines) {
      final number = l.lastLine.last;
      final lastWord = l.lastLine[l.lastLine.length - 2];
      final leaders = l.on.dots.where((d) => (d.y - number.y).abs() < 6);
      expect(leaders, hasLength(1), reason: 'one leader for "${l.title}"');
      final leader = leaders.single;
      expect(leader.x1, greaterThan(lastWord.x), reason: '"${l.title}" leader starts after its text');
      expect(leader.x2, lessThan(number.x), reason: '"${l.title}" leader ends before its number');
      expect(leader.x2 - leader.x1, greaterThanOrEqualTo(20), reason: '"${l.title}" leader visible');
      expect(number.x, inInclusiveRange(530, 555), reason: '"${l.title}" number at the margin');
      // Page numbers share one weight, whether the entry is a chapter
      // (bold title) or a recipe.
      expect(number.font, endsWith('Lora-Regular'), reason: '"${l.title}" page number weight');
    }
    expect(lines.first.lastLine.first.font, endsWith('Lora-Bold'), reason: 'chapter titles in bold');
    expect(lines[1].lastLine.first.font, endsWith('Lora-Regular'), reason: 'recipe titles regular');
  });

  test('pdf-export: Long index', () async {
    final book = await fix.repo.createBook(title: 'Libro');
    final ch = await fix.repo.createChapter(book.id, title: 'Recetario');
    for (var i = 1; i <= 120; i++) {
      await fix.repo.createRecipe(ch.id, {
        'title': 'Receta ${i.toString().padLeft(3, '0')}',
        'preparation': 'Paso.',
      });
    }
    final out = await read(await pdf.buildBookPdf(book.id, outputDir: outDir));

    expect(
      out.pages.where((p) => p.links.isNotEmpty).length,
      greaterThan(1),
      reason: 'the index spans several pages',
    );
    final lines = indexLines(out);
    expect(lines, hasLength(121));
    for (final l in lines) {
      expect(
        startsWith(out.pages[l.page - 1], l.title),
        isTrue,
        reason: '"${l.title}" listed on page ${l.page}',
      );
    }
  });

  test('pdf-export: Clickable entries', () async {
    final out = await read(await pdf.buildBookPdf(await indexedBook(), outputDir: outDir));
    final dests = out.namedDests;
    var checked = 0;
    for (final page in out.pages.where((p) => p.links.isNotEmpty)) {
      for (final link in page.links) {
        final title = page.bodyRuns
            .where(
              (r) =>
                  r.y >= link.bottom - 1 &&
                  r.y <= link.top + 1 &&
                  !RegExp(r'^\d+$').hasMatch(r.text.trim()),
            )
            .map((r) => r.text.trim())
            .join(' ');
        final target = dests[link.dest];
        expect(target, isNotNull, reason: 'link to ${link.dest}');
        expect(
          startsWith(out.pages[target!], title),
          isTrue,
          reason: '"$title" links to page ${target + 1}: ${out.pages[target].text}',
        );
        checked++;
      }
    }
    expect(checked, 6);
  });

  test('pdf-export: Book without chapters', () async {
    final book = await fix.repo.createBook(title: 'Libro', presentation: 'Solo presentacion.');
    final out = await read(await pdf.buildBookPdf(book.id, outputDir: outDir));
    expect(out.pageCount, 2);
    expect(out.orderedText, isNot(contains('Índice')));
    expect(out.pages.expand((p) => p.links), isEmpty);
  });

  test('pdf-export: Numbered pages', () async {
    final out = await read(await pdf.buildBookPdf(await indexedBook(), outputDir: outDir));
    final pages = out.pages;
    expect(pages[0].footer, isNull, reason: 'the cover has no page number');
    for (var i = 1; i < pages.length; i++) {
      expect(pages[i].footer?.text.trim(), '${i + 1}', reason: 'page ${i + 1}');
    }

    // Recipe PDFs keep unnumbered pages.
    final book = await fix.repo.createBook(title: 'Otro');
    final ch = await fix.repo.createChapter(book.id, title: 'Cap');
    final r = await fix.repo.createRecipe(ch.id, {
      'title': 'Larga',
      'preparation': [for (var i = 1; i <= 80; i++) 'Paso $i.'].join('\n\n'),
    });
    final recipe = await read(await pdf.buildRecipePdf(r.id, outputDir: outDir));
    expect(recipe.pages.length, greaterThan(1));
    expect(recipe.pages.where((p) => p.footer != null), isEmpty);
  });

  test('pdf-export: Outline tree', () async {
    final out = await read(await pdf.buildBookPdf(await indexedBook(), outputDir: outDir));
    final outline = out.outline;
    expect(outline.map((o) => '${o.depth}:${o.title}'), [
      '0:Índice',
      '0:Setas',
      '1:Boletus',
      '2:Boletus a la plancha',
      '1:Setas al ajillo',
      '0:Postres',
      '1:Flan',
    ]);
    final dests = out.namedDests;
    for (final item in outline) {
      final page = dests[item.dest];
      expect(page, isNotNull, reason: item.toString());
      expect(
        startsWith(out.pages[page!], item.title),
        isTrue,
        reason: '$item -> page ${page + 1}: ${out.pages[page].text}',
      );
    }
  });

  test('pdf-export: Outline collapsed', () async {
    final out = await read(await pdf.buildBookPdf(await indexedBook(), outputDir: outDir));
    final outline = out.outline;
    expect(out.outlineRootCount, greaterThan(0), reason: 'top level shown');
    for (var i = 0; i < outline.length; i++) {
      final hasChildren = i + 1 < outline.length && outline[i + 1].depth > outline[i].depth;
      if (hasChildren) {
        expect(outline[i].count, lessThan(0), reason: '${outline[i]} is closed');
      }
    }
    expect(outline.where((o) => o.count < 0).map((o) => o.title), ['Setas', 'Boletus', 'Postres']);
  });
}
