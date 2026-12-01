import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:markdown/markdown.dart' as md;
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:recetarios/data/book_index.dart';
import 'package:recetarios/data/local/image_store.dart';
import 'package:recetarios/data/local/local_repository.dart';
import 'package:recetarios/data/local/settings_store.dart';
import 'package:recetarios/data/models.dart';
import 'package:recetarios/data/table_data.dart';

/// Loads a bundled asset's bytes; [PdfService] uses it for its fonts.
typedef FontLoader = Future<ByteData> Function(String assetPath);

class PdfService {
  /// [compress] is true in the app; tests pass false so page objects and
  /// text can be inspected in the output file. [fontLoader] defaults to the
  /// app's asset bundle; tests read the same files from disk.
  PdfService(
    ImageStore imageStore,
    LocalRepository repo,
    SettingsStore settings, {
    this.compress = true,
    FontLoader? fontLoader,
  }) : _imageStore = imageStore,
       _repo = repo,
       _settings = settings,
       _fontLoader = fontLoader ?? rootBundle.load;

  /// Embedded PDF typeface (see assets/fonts/README.md).
  static const regularFontAsset = 'assets/fonts/Lora-Regular.ttf';
  static const boldFontAsset = 'assets/fonts/Lora-Bold.ttf';
  static const italicFontAsset = 'assets/fonts/Lora-Italic.ttf';
  static const boldItalicFontAsset = 'assets/fonts/Lora-BoldItalic.ttf';

  final ImageStore _imageStore;
  final LocalRepository _repo;
  final SettingsStore _settings;
  final bool compress;
  final FontLoader _fontLoader;
  Future<pw.ThemeData>? _theme;

  /// Glyph metrics of Lora Bold (the widest face), to size table columns.
  TtfParser? _boldMetrics;

  /// Lora Regular/Bold/Italic/Bold Italic as the document theme, loaded once
  /// per service.
  Future<pw.ThemeData> _loadTheme() => _theme ??= () async {
    final regular = await _fontLoader(regularFontAsset);
    final bold = await _fontLoader(boldFontAsset);
    final italic = await _fontLoader(italicFontAsset);
    final boldItalic = await _fontLoader(boldItalicFontAsset);
    _boldMetrics = TtfParser(bold);
    return pw.ThemeData.withFont(
      base: pw.Font.ttf(regular),
      bold: pw.Font.ttf(bold),
      italic: pw.Font.ttf(italic),
      boldItalic: pw.Font.ttf(boldItalic),
    );
  }();

  Future<pw.Document> _newDocument() async =>
      pw.Document(compress: compress, theme: await _loadTheme());

  /// A flowing section (recipe, chapter, book opening). Trailing spacers are
  /// dropped: when the content ends within a spacer's height of the bottom
  /// margin, MultiPage would start a page holding only that spacer.
  /// Book sections are [numbered] with a page-number footer; recipe PDFs
  /// are not.
  pw.MultiPage _section(List<pw.Widget> widgets, {bool numbered = false}) {
    final content = [...widgets];
    while (content.isNotEmpty && content.last is pw.SizedBox) {
      content.removeLast();
    }
    return pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      footer: numbered ? _pageNumber : null,
      build: (context) => content,
    );
  }

  Future<String> buildRecipePdf(
    String recipeId, {
    bool includeIntroduction = true,
    bool includeImages = true,
    String? outputDir,
  }) async {
    final recipe = await _repo.getRecipe(recipeId);
    final dir = outputDir ?? await _settings.get('pdf_output_dir') ?? Directory.systemTemp.path;
    await Directory(dir).create(recursive: true);
    final path = p.join(dir, _sanitize('${recipe.title}.pdf'));

    final pdf = await _newDocument();
    pdf.addPage(
      _section(
        _buildRecipePage(
          recipe,
          includeIntroduction: includeIntroduction,
          includeImages: includeImages,
        ),
      ),
    );

    await File(path).writeAsBytes(await pdf.save());
    return path;
  }

  Future<String> buildBookPdf(String bookId, {String? outputDir}) async {
    final book = await _repo.getBook(bookId);
    final dir = outputDir ?? await _settings.get('pdf_output_dir') ?? Directory.systemTemp.path;
    await Directory(dir).create(recursive: true);
    final path = p.join(dir, _sanitize('${book.title}.pdf'));

    final pdf = await _newDocument();

    // Cover: title and cover image.
    final cover = book.coverImage == null
        ? null
        : _image(book.coverImage!, maxWidth: 400, maxHeight: 480);
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) => pw.Center(
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text(
                book.title,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: 32, fontWeight: pw.FontWeight.bold),
              ),
              if (cover != null) ...[pw.SizedBox(height: 32), cover],
            ],
          ),
        ),
      ),
    );

    // Presentation and note, formatted, on the following page(s).
    final opening = [..._markdownToPdf(book.presentation), ..._noteSection(book.note)];
    if (opening.isNotEmpty) pdf.addPage(_section(opening, numbered: true));
    final pages = pdf.document.pdfPageList.pages;
    final openingEnd = pages.length;

    // Chapters and recipes in index order (each chapter, then its
    // sub-chapters, then its recipes), recording where each one starts.
    final entries = await buildBookIndex(
      bookId,
      listChapters: (bookId, parentId) => _repo.listChapters(bookId, parentChapterId: parentId),
      listRecipes: _repo.listRecipes,
    );
    final starts = <int>[];
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      starts.add(pages.length);
      if (entry.isChapter) {
        _addChapterSection(pdf, await _repo.getChapter(entry.id), entry.depth, anchor: 'e$i');
      } else {
        pdf.addPage(
          _section(
            _buildRecipePage(await _repo.getRecipe(entry.id), anchor: 'e$i'),
            numbered: true,
          ),
        );
      }
    }

    // The index goes after the opening. Its own length shifts every page
    // number, so measure it first (in a scratch document) and then insert it;
    // page-number footers are drawn at save time, from final positions.
    if (entries.isNotEmpty) {
      var indexPages = 1;
      for (var round = 0; round < 5; round++) {
        final scratch = await _newDocument();
        scratch.addPage(_indexSection(entries, starts, indexPages));
        final measured = scratch.document.pdfPageList.pages.length;
        if (measured == indexPages) break;
        indexPages = measured;
      }
      final before = pages.length;
      pdf.addPage(_indexSection(entries, starts, indexPages), index: openingEnd);
      if (pages.length - before != indexPages) {
        throw StateError('Book index took ${pages.length - before} pages, expected $indexPages');
      }
      // Sidebar bookmarks: "Índice", then the book's tree, nested by level.
      // Built here from the entries rather than by outline widgets, which
      // would be created in layout order (single pages lay out at save time).
      final root = pdf.document.outline;
      root.add(PdfOutline(pdf.document, title: 'Índice', anchor: _indexDest));
      final parents = <PdfOutline>[root]; // parents[d]: where depth d goes
      for (var i = 0; i < entries.length; i++) {
        final entry = entries[i];
        final item = PdfOutline(pdf.document, title: entry.title, anchor: 'e$i');
        parents.length = entry.depth + 1;
        parents[entry.depth].add(item);
        if (entry.isChapter) parents.add(item);
      }
    }

    await File(path).writeAsBytes(await pdf.save());
    return path;
  }

  /// A chapter's own page(s): title (smaller for deeper levels), cover
  /// image, formatted introduction and note. A chapter with nothing but a
  /// title keeps a centred title page.
  void _addChapterSection(pw.Document pdf, ChapterDetail chapter, int depth, {String? anchor}) {
    final title = _anchored(
      anchor,
      pw.Text(
        chapter.title,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          fontSize: const [24.0, 20.0, 18.0][depth.clamp(0, 2)],
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
    final cover = chapter.coverImage == null
        ? null
        : _image(chapter.coverImage!, maxWidth: 400, maxHeight: 300);
    final body = [..._markdownToPdf(chapter.presentation), ..._noteSection(chapter.note)];

    if (cover == null && body.isEmpty) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          build: (context) => pw.Column(
            children: [
              pw.Expanded(child: pw.Center(child: title)),
              _pageNumber(context),
            ],
          ),
        ),
      );
      return;
    }
    pdf.addPage(
      _section([
        pw.Center(child: title),
        pw.SizedBox(height: 16),
        if (cover != null) ...[pw.Center(child: cover), pw.SizedBox(height: 16)],
        ...body,
      ], numbered: true),
    );
  }

  /// [child] as a named destination (target of index links and bookmarks)
  /// when [anchor] is given.
  pw.Widget _anchored(String? anchor, pw.Widget child) =>
      anchor == null ? child : pw.Anchor(name: anchor, child: child);

  /// Page-number footer of book pages: centred, small and grey.
  pw.Widget _pageNumber(pw.Context context) => pw.Container(
    alignment: pw.Alignment.center,
    margin: const pw.EdgeInsets.only(top: 8),
    child: pw.Text(
      '${context.pageNumber}',
      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
    ),
  );

  static const _indexDest = 'indice';

  /// The book index: "Índice", then one line per entry, indented by level,
  /// with a dot leader to the number of the page where the entry starts
  /// ([starts] are 0-based pages counted without the index, which takes
  /// [indexPages] pages), each line linking to its entry's bookmark.
  pw.MultiPage _indexSection(List<BookIndexEntry> entries, List<int> starts, int indexPages) {
    pw.Widget line(int i) {
      final entry = entries[i];
      final style = entry.isChapter ? pw.TextStyle(fontWeight: pw.FontWeight.bold) : null;
      final number = '${starts[i] + indexPages + 1}';
      final indent = _indexIndent * entry.depth;
      // The title is broken into lines here (measured with the font's own
      // glyph widths), so the last line is known: it gets the dot leader,
      // filling the gap between its end and the number at the right margin.
      final titleLines = _wrapWords(
        entry.title,
        _contentWidth - indent - _emWidth(number) * _bodySize - 2 * _leaderGap - _minLeader,
      );
      return pw.Padding(
        padding: pw.EdgeInsets.only(left: indent, bottom: 4),
        child: pw.Link(
          destination: 'e$i',
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (final text in titleLines.sublist(0, titleLines.length - 1))
                pw.Text(text, style: style),
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(titleLines.last, style: style),
                  pw.Expanded(
                    child: pw.Container(
                      height: 1,
                      margin: const pw.EdgeInsets.fromLTRB(_leaderGap, 0, _leaderGap, 3),
                      decoration: const pw.BoxDecoration(
                        border: pw.Border(
                          bottom: pw.BorderSide(
                            color: PdfColors.grey600,
                            width: 0.8,
                            style: pw.BorderStyle.dotted,
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Numbers in one weight for every entry; only titles
                  // tell chapters (bold) from recipes.
                  pw.Text(number),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return _section([
      _anchored(
        _indexDest,
        pw.Text('Índice', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
      ),
      pw.SizedBox(height: 16),
      for (var i = 0; i < entries.length; i++) line(i),
    ], numbered: true);
  }

  /// "Notas" heading and the note text; empty when there is no note.
  List<pw.Widget> _noteSection(String? note) => note == null || note.isEmpty
      ? []
      : [
          pw.Text('Notas', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          ..._markdownToPdf(note),
        ];

  static const _photoWidth = 200.0;
  static const _photoMaxHeight = 260.0;
  static const _maxLinesBesidePhoto = 30;

  /// The ingredients section ("Ingredientes", servings, groups, bullets);
  /// empty when the recipe has no ingredient groups.
  List<pw.Widget> _ingredientWidgets(IngredientsList ing) {
    if (ing.groups.isEmpty) return [];
    return [
      pw.Text('Ingredientes', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 6),
      if (ing.servings != null && ing.servings!.isNotEmpty) ...[
        pw.Text('Para: ${ing.servings}'),
        pw.SizedBox(height: 4),
      ],
      for (final group in ing.groups) ...[
        if (group.title != null && group.title!.isNotEmpty)
          pw.Text(group.title!, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        for (final item in group.items) _bullet(pw.Text(item)),
      ],
      pw.SizedBox(height: 12),
    ];
  }

  /// Printed lines of the ingredients section (heading and items).
  int _ingredientLines(IngredientsList ing) =>
      ing.groups.fold(2, (n, g) => n + g.items.length + (g.title?.isNotEmpty == true ? 1 : 0));

  /// A stored image scaled to fit [maxWidth] x [maxHeight], keeping its
  /// aspect ratio; null if the file is missing or unreadable.
  pw.Widget? _image(String hash, {required double maxWidth, required double maxHeight}) {
    final path = _imageStore.pathFor(hash);
    if (path == null) return null;
    try {
      final image = pw.MemoryImage(File(path).readAsBytesSync());
      final w = (image.width ?? 1).toDouble(), h = (image.height ?? 1).toDouble();
      final scale = [maxWidth / w, maxHeight / h].reduce((a, b) => a < b ? a : b);
      return pw.Image(image, width: w * scale, height: h * scale);
    } catch (_) {
      return null;
    }
  }

  List<pw.Widget> _buildRecipePage(
    Recipe recipe, {
    bool includeIntroduction = true,
    bool includeImages = true,
    String? anchor,
  }) {
    final widgets = <pw.Widget>[];
    final title = _anchored(
      anchor,
      pw.Text(recipe.title, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
    );
    final ingredients = _ingredientWidgets(recipe.ingredients);
    final photo = includeImages && recipe.image != null
        ? _image(recipe.image!, maxWidth: _photoWidth, maxHeight: _photoMaxHeight)
        : null;

    if (photo == null) {
      widgets.add(title);
      widgets.add(pw.SizedBox(height: 12));
    } else {
      // Photo floats right of the title and ingredients; everything else
      // starts below it. A Row can't split across pages, so very long
      // ingredient lists flow below the photo instead of beside it.
      final ingredientsBeside = _ingredientLines(recipe.ingredients) <= _maxLinesBesidePhoto;
      widgets.add(
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [title, pw.SizedBox(height: 12), if (ingredientsBeside) ...ingredients],
              ),
            ),
            pw.SizedBox(width: 16),
            photo,
          ],
        ),
      );
      widgets.add(pw.SizedBox(height: 12));
      if (ingredientsBeside) ingredients.clear();
    }

    if (includeIntroduction && recipe.introduction.isNotEmpty) {
      widgets.add(
        pw.Text('Introducción', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
      );
      widgets.add(pw.SizedBox(height: 6));
      widgets.addAll(_markdownToPdf(recipe.introduction, includeImages: includeImages));
      widgets.add(pw.SizedBox(height: 12));
    }

    widgets.addAll(ingredients);

    if (recipe.preparation.isNotEmpty) {
      widgets.add(
        pw.Text('Preparación', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
      );
      widgets.add(pw.SizedBox(height: 6));
      widgets.addAll(_markdownToPdf(recipe.preparation, includeImages: includeImages));
      widgets.add(pw.SizedBox(height: 12));
    }

    if (recipe.note != null && recipe.note!.isNotEmpty) {
      widgets.add(
        pw.Text('Notas', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
      );
      widgets.add(pw.SizedBox(height: 6));
      widgets.addAll(_markdownToPdf(recipe.note!, includeImages: includeImages));
    }

    return widgets;
  }

  /// A list item: "•" in a fixed-width column, so wrapped lines align with
  /// the item text (hanging indent).
  pw.Widget _bullet(pw.Widget item) => pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.SizedBox(width: 12, child: pw.Text('•')),
      pw.Expanded(child: item),
    ],
  );

  /// Markdown inline text with bold, italic and bold italic, parsed by the
  /// same `markdown` package the screens use. Other inline elements (links,
  /// code) contribute their text. `span` lets a paragraph taller than a page
  /// continue on the next one.
  pw.Widget _inline(String text, {pw.TextStyle? style}) {
    final spans = <pw.InlineSpan>[];
    void walk(List<md.Node> nodes, bool bold, bool italic) {
      for (final node in nodes) {
        if (node is md.Element) {
          if (node.tag == 'br') {
            spans.add(const pw.TextSpan(text: '\n'));
            continue;
          }
          walk(node.children ?? const [], bold || node.tag == 'strong', italic || node.tag == 'em');
        } else if (node.textContent.isNotEmpty) {
          spans.add(
            pw.TextSpan(
              text: node.textContent,
              style: pw.TextStyle(
                fontWeight: bold ? pw.FontWeight.bold : null,
                fontStyle: italic ? pw.FontStyle.italic : null,
              ),
            ),
          );
        }
      }
    }

    walk(md.Document(encodeHtml: false).parseInline(text), false, false);
    return pw.RichText(
      text: pw.TextSpan(style: style, children: spans),
      overflow: pw.TextOverflow.span,
    );
  }

  static final _imageToken = RegExp(r'!\[([^\]]*)\]\(image://([0-9a-fA-F]{64})\)');
  static final _delimiterRow = RegExp(r'^\s*\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?\s*$');
  static bool _isTableLine(String line) => line.trimLeft().startsWith('|');

  /// Width of the page's text area: A4 minus the 40 pt margins on both sides.
  static final _contentWidth = PdfPageFormat.a4.width - 2 * 40;
  static const _bodySize = 12.0; // the theme's default text size
  static const _minTableSize = 7.0;
  static const _cellPadding = 4.0;
  static const _cellImageMaxHeight = 200.0;

  static const _indexIndent = 14.0; // per level
  static const _leaderGap = 4.0; // between the dots and the text either side
  static const _minLeader = 24.0; // shortest dot leader

  /// [text] broken into lines no wider than [maxWidth] points at the body
  /// size, measured in Lora Bold (the widest face, so lines in the regular
  /// face fit too). A word longer than a line gets a line of its own.
  List<String> _wrapWords(String text, double maxWidth) {
    final lines = <String>[];
    var current = '';
    for (final word in text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty)) {
      final candidate = current.isEmpty ? word : '$current $word';
      if (current.isNotEmpty && _emWidth(candidate) * _bodySize > maxWidth) {
        lines.add(current);
        current = word;
      } else {
        current = candidate;
      }
    }
    return [...lines, current];
  }

  /// Width of [word] in em of Lora Bold (the widest face).
  double _emWidth(String word) {
    final metrics = _boldMetrics;
    var em = 0.0;
    for (final c in word.runes) {
      final glyph = metrics?.charToGlyphIndexMap[c];
      em += metrics?.glyphInfoMap[glyph]?.advanceWidth ?? 0.6;
    }
    return em;
  }

  /// A GFM table as a bordered grid. An all-empty header row is dropped.
  /// Type size: the largest (up to the body size) at which every column
  /// fits its longest word; columns get page width in proportion to the
  /// width they need. The header row repeats when the table breaks pages.
  pw.Widget _table(TableData data, {required bool includeImages}) {
    final hasHeader = data.cells.first.any((c) => c.trim().isNotEmpty);
    final rows = hasHeader ? data.cells : data.cells.sublist(1);
    final cols = data.colCount;
    if (rows.isEmpty || cols == 0) return pw.SizedBox();

    final longestEm = List.filled(cols, 3.0); // room for an image-only column
    for (final row in rows) {
      for (var c = 0; c < cols; c++) {
        final words = row[c]
            .replaceAllMapped(_imageToken, (m) => ' ${m[1]} ')
            .replaceAll(RegExp(r'[*_]'), '')
            .split(RegExp(r'\s+'));
        for (final w in words) {
          longestEm[c] = math.max(longestEm[c], _emWidth(w));
        }
      }
    }
    final padding = cols * 2 * _cellPadding + 1; // + border slack
    final totalEm = longestEm.fold(0.0, (a, b) => a + b);
    final fitting = (_contentWidth - padding) / totalEm;
    final size = ((fitting * 2).floor() / 2).clamp(_minTableSize, _bodySize);
    final needed = [for (final em in longestEm) em * size + 2 * _cellPadding];
    final totalNeeded = needed.fold(0.0, (a, b) => a + b);
    final widths = [for (final n in needed) n / totalNeeded * _contentWidth];

    pw.TableRow tableRow(List<String> cells, {bool header = false}) => pw.TableRow(
      repeat: header,
      decoration: header ? const pw.BoxDecoration(color: PdfColors.grey200) : null,
      children: [
        for (var c = 0; c < cols; c++)
          _tableCell(cells[c], widths[c], size, header: header, includeImages: includeImages),
      ],
    );

    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
      columnWidths: {for (var c = 0; c < cols; c++) c: pw.FixedColumnWidth(widths[c])},
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.top,
      children: [
        for (var r = 0; r < rows.length; r++) tableRow(rows[r], header: hasHeader && r == 0),
      ],
    );
  }

  /// A table cell: its images (scaled to the column, captioned) or, with
  /// images excluded, just their captions; then its text.
  pw.Widget _tableCell(
    String cell,
    double width,
    double size, {
    required bool header,
    required bool includeImages,
  }) {
    final style = pw.TextStyle(
      fontSize: size,
      fontWeight: header ? pw.FontWeight.bold : null,
      lineSpacing: 1,
    );
    final children = <pw.Widget>[];
    for (final m in _imageToken.allMatches(cell)) {
      final caption = m[1]!.trim();
      if (!includeImages) {
        if (caption.isNotEmpty) children.add(_inline(caption, style: style));
        continue;
      }
      final image = _image(
        m[2]!,
        maxWidth: width - 2 * _cellPadding,
        maxHeight: _cellImageMaxHeight,
      );
      if (image == null) continue; // missing file: skipped, as elsewhere
      children.add(image);
      if (caption.isNotEmpty) {
        children.add(_inline(caption, style: style.copyWith(fontSize: math.min(size, 9))));
      }
      children.add(pw.SizedBox(height: 2));
    }
    final text = cell.replaceAll(_imageToken, '').trim();
    if (text.isNotEmpty) children.add(_inline(text, style: style));
    return pw.Padding(
      padding: const pw.EdgeInsets.all(_cellPadding),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: children),
    );
  }

  List<pw.Widget> _markdownToPdf(String markdown, {bool includeImages = true}) {
    final widgets = <pw.Widget>[];
    final buffer = StringBuffer();

    // One widget per paragraph.
    void flushBuffer() {
      final text = buffer.toString().trim();
      if (text.isNotEmpty) {
        widgets.add(_inline(text));
        widgets.add(pw.SizedBox(height: 6));
      }
      buffer.clear();
    }

    final lines = markdown.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.trim().isEmpty) {
        flushBuffer();
        continue;
      }
      // A GFM table: `|` lines whose second line is the delimiter row.
      if (_isTableLine(line) && i + 1 < lines.length && _delimiterRow.hasMatch(lines[i + 1])) {
        flushBuffer();
        var end = i;
        while (end < lines.length && _isTableLine(lines[end])) {
          end++;
        }
        widgets.add(
          _table(
            TableData.fromMarkdown(lines.sublist(i, end).join('\n')),
            includeImages: includeImages,
          ),
        );
        widgets.add(pw.SizedBox(height: 6));
        i = end - 1;
        continue;
      }
      if (line.startsWith('## ')) {
        flushBuffer();
        widgets.add(
          _inline(
            line.substring(3),
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
        );
        continue;
      }
      if (line.startsWith('### ')) {
        flushBuffer();
        widgets.add(
          _inline(
            line.substring(4),
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
        );
        continue;
      }
      if (line.startsWith('- ') || line.startsWith('* ')) {
        flushBuffer();
        widgets.add(_bullet(_inline(line.substring(2))));
        continue;
      }
      final imgMatch = _imageToken.firstMatch(line);
      if (imgMatch != null) {
        flushBuffer();
        if (includeImages) {
          final hash = imgMatch.group(2)!;
          final caption = imgMatch.group(1) ?? '';
          final imgPath = _imageStore.pathFor(hash);
          if (imgPath != null) {
            try {
              final imgBytes = Uint8List.fromList(File(imgPath).readAsBytesSync());
              widgets.add(pw.Image(pw.MemoryImage(imgBytes), width: 400));
              if (caption.isNotEmpty) {
                widgets.add(pw.Text(caption, style: const pw.TextStyle(fontSize: 10)));
              }
              widgets.add(pw.SizedBox(height: 8));
            } catch (_) {}
          }
        }
        continue;
      }
      buffer.writeln(line);
    }
    flushBuffer();
    return widgets;
  }

  static String _sanitize(String name) => name.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_').trim();
}
