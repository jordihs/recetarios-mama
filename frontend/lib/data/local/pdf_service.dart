import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:recetarios/data/local/image_store.dart';
import 'package:recetarios/data/local/local_repository.dart';
import 'package:recetarios/data/local/settings_store.dart';
import 'package:recetarios/data/models.dart';

/// Loads a bundled asset's bytes; [PdfService] uses it for its fonts.
typedef FontLoader = Future<ByteData> Function(String assetPath);

class PdfService {
  /// [compress] is true in the app; tests pass false so page objects and
  /// text can be inspected in the output file. [fontLoader] defaults to the
  /// app's asset bundle; tests read the same files from disk.
  PdfService(ImageStore imageStore, LocalRepository repo, SettingsStore settings,
      {this.compress = true, FontLoader? fontLoader})
      : _imageStore = imageStore,
        _repo = repo,
        _settings = settings,
        _fontLoader = fontLoader ?? rootBundle.load;

  /// Embedded PDF typeface (see assets/fonts/README.md).
  static const regularFontAsset = 'assets/fonts/Lora-Regular.ttf';
  static const boldFontAsset = 'assets/fonts/Lora-Bold.ttf';

  final ImageStore _imageStore;
  final LocalRepository _repo;
  final SettingsStore _settings;
  final bool compress;
  final FontLoader _fontLoader;
  Future<pw.ThemeData>? _theme;

  /// Lora Regular/Bold as the document theme, loaded once per service.
  Future<pw.ThemeData> _loadTheme() => _theme ??= () async {
        final regular = await _fontLoader(regularFontAsset);
        final bold = await _fontLoader(boldFontAsset);
        return pw.ThemeData.withFont(base: pw.Font.ttf(regular), bold: pw.Font.ttf(bold));
      }();

  Future<pw.Document> _newDocument() async =>
      pw.Document(compress: compress, theme: await _loadTheme());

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
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      build: (context) => _buildRecipePage(
        recipe,
        includeIntroduction: includeIntroduction,
        includeImages: includeImages,
      ),
    ));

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
    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      build: (context) => pw.Center(
        child: pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          children: [
            pw.Text(book.title,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(fontSize: 32, fontWeight: pw.FontWeight.bold)),
            if (cover != null) ...[pw.SizedBox(height: 32), cover],
          ],
        ),
      ),
    ));

    // Presentation and note, formatted, on the following page(s).
    final opening = [
      ..._markdownToPdf(book.presentation),
      ..._noteSection(book.note),
    ];
    if (opening.isNotEmpty) {
      pdf.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => opening,
      ));
    }

    // Chapters in screen order: each chapter, then its sub-chapters, then its recipes.
    Future<void> addChapter(ItemSummary summary, int depth) async {
      final chapter = await _repo.getChapter(summary.id);
      _addChapterSection(pdf, chapter, depth);
      for (final sub in await _repo.listChapters(bookId, parentChapterId: chapter.id)) {
        await addChapter(sub, depth + 1);
      }
      for (final item in await _repo.listRecipes(chapter.id)) {
        final recipe = await _repo.getRecipe(item.id);
        pdf.addPage(pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          build: (context) => _buildRecipePage(recipe),
        ));
      }
    }

    for (final chapter in await _repo.listChapters(bookId)) {
      await addChapter(chapter, 0);
    }

    await File(path).writeAsBytes(await pdf.save());
    return path;
  }

  /// A chapter's own page(s): title (smaller for deeper levels), cover
  /// image, formatted introduction and note. A chapter with nothing but a
  /// title keeps a centred title page.
  void _addChapterSection(pw.Document pdf, ChapterDetail chapter, int depth) {
    final title = pw.Text(chapter.title,
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
            fontSize: const [24.0, 20.0, 18.0][depth.clamp(0, 2)], fontWeight: pw.FontWeight.bold));
    final cover = chapter.coverImage == null
        ? null
        : _image(chapter.coverImage!, maxWidth: 400, maxHeight: 300);
    final body = [..._markdownToPdf(chapter.presentation), ..._noteSection(chapter.note)];

    if (cover == null && body.isEmpty) {
      pdf.addPage(pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) => pw.Center(child: title),
      ));
      return;
    }
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      build: (context) => [
        pw.Center(child: title),
        pw.SizedBox(height: 16),
        if (cover != null) ...[pw.Center(child: cover), pw.SizedBox(height: 16)],
        ...body,
      ],
    ));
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
        for (final item in group.items) _bullet(item),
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
  }) {
    final widgets = <pw.Widget>[];
    final title = pw.Text(recipe.title,
        style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold));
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
      widgets.add(pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                title,
                pw.SizedBox(height: 12),
                if (ingredientsBeside) ...ingredients,
              ],
            ),
          ),
          pw.SizedBox(width: 16),
          photo,
        ],
      ));
      widgets.add(pw.SizedBox(height: 12));
      if (ingredientsBeside) ingredients.clear();
    }

    if (includeIntroduction && recipe.introduction.isNotEmpty) {
      widgets.add(pw.Text('Introducción',
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)));
      widgets.add(pw.SizedBox(height: 6));
      widgets.addAll(_markdownToPdf(recipe.introduction, includeImages: includeImages));
      widgets.add(pw.SizedBox(height: 12));
    }

    widgets.addAll(ingredients);

    if (recipe.preparation.isNotEmpty) {
      widgets.add(pw.Text('Preparación',
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)));
      widgets.add(pw.SizedBox(height: 6));
      widgets.addAll(_markdownToPdf(recipe.preparation, includeImages: includeImages));
      widgets.add(pw.SizedBox(height: 12));
    }

    if (recipe.note != null && recipe.note!.isNotEmpty) {
      widgets.add(pw.Text('Notas',
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)));
      widgets.add(pw.SizedBox(height: 6));
      widgets.addAll(_markdownToPdf(recipe.note!, includeImages: includeImages));
    }

    return widgets;
  }

  /// A list item: "•" in a fixed-width column, so wrapped lines align with
  /// the item text (hanging indent).
  pw.Widget _bullet(String text) => pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(width: 12, child: pw.Text('•')),
          pw.Expanded(child: pw.Text(text)),
        ],
      );

  List<pw.Widget> _markdownToPdf(String markdown, {bool includeImages = true}) {
    final widgets = <pw.Widget>[];
    final buffer = StringBuffer();

    // One widget per paragraph; `span` lets a paragraph taller than a page
    // continue on the next one (pw.Text can't break across pages otherwise).
    void flushBuffer() {
      final text = buffer.toString().trim();
      if (text.isNotEmpty) {
        widgets.add(pw.Text(text, overflow: pw.TextOverflow.span));
        widgets.add(pw.SizedBox(height: 6));
      }
      buffer.clear();
    }

    for (final line in markdown.split('\n')) {
      if (line.trim().isEmpty) {
        flushBuffer();
        continue;
      }
      if (line.startsWith('## ')) {
        flushBuffer();
        widgets.add(pw.Text(line.substring(3),
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)));
        continue;
      }
      if (line.startsWith('### ')) {
        flushBuffer();
        widgets.add(pw.Text(line.substring(4),
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)));
        continue;
      }
      if (line.startsWith('- ') || line.startsWith('* ')) {
        flushBuffer();
        widgets.add(_bullet(line.substring(2)));
        continue;
      }
      final imgMatch =
          RegExp(r'!\[([^\]]*)\]\(image://([0-9a-fA-F]{64})\)').firstMatch(line);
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

  static String _sanitize(String name) =>
      name.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_').trim();
}
