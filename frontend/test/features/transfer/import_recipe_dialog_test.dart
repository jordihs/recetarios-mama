import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:recetarios/data/local/item_file_service.dart';
import 'package:recetarios/data/models.dart';
import 'package:recetarios/features/transfer/import_recipe_dialog.dart';
import 'package:recetarios/l10n/app_localizations.dart';

final _books = [
  ItemSummary(id: 'cocina', title: 'Cocina'),
  ItemSummary(id: 'postres', title: 'Postres'),
];

/// Opens the dialog for a recipe from Cocina › Arroces › Paellas; the
/// returned list receives the dialog's result when it closes.
Future<List<ImportRecipeChoice?>> _open(WidgetTester tester, {String? initialBookId}) async {
  final results = <ImportRecipeChoice?>[];
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => results.add(
            await showDialog<ImportRecipeChoice>(
              context: context,
              builder: (_) => ImportRecipeDialog(
                recipeTitle: 'Paella',
                originChapters: const ['Arroces', 'Paellas'],
                books: _books,
                initialBookId: initialBookId,
                chaptersOf: (bookId) async => bookId == 'cocina'
                    ? const [
                        (id: 'arroces', path: 'Arroces'),
                        (id: 'paellas', path: 'Arroces › Paellas'),
                      ]
                    : const [(id: 'flanes', path: 'Flanes')],
                originIn: (bookId) async => bookId == 'cocina'
                    ? const ChapterPath('paellas', [])
                    : const ChapterPath(null, ['Arroces', 'Paellas']),
              ),
            ),
          ),
          child: const Text('abrir'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return results;
}

FilledButton _importButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Importar'));

void main() {
  testWidgets('book-recipe-exchange: Book not in the library', (tester) async {
    final results = await _open(tester);
    expect(find.text('Importar «Paella»'), findsOneWidget);
    expect(_importButton(tester).onPressed, isNull, reason: 'no book chosen yet');

    await tester.tap(find.byKey(ImportRecipeDialog.bookFieldKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Postres').last);
    await tester.pumpAndSettle();

    expect(find.text('Capítulo original: Arroces › Paellas (se creará)'), findsOneWidget);
    expect(_importButton(tester).onPressed, isNotNull);
    await tester.tap(find.text('Importar'));
    await tester.pumpAndSettle();
    expect(results.single?.bookId, 'postres');
    expect(results.single?.chapterId, isNull);
  });

  testWidgets('book-recipe-exchange: matched book and original chapter are preselected', (
    tester,
  ) async {
    final results = await _open(tester, initialBookId: 'cocina');
    expect(find.text('Cocina'), findsOneWidget);
    expect(find.text('Capítulo original: Arroces › Paellas'), findsOneWidget);
    expect(_importButton(tester).onPressed, isNotNull);

    // Accepting straight away imports into the original chapter.
    await tester.tap(find.text('Importar'));
    await tester.pumpAndSettle();
    expect(results.single?.bookId, 'cocina');
    expect(results.single?.chapterId, isNull);
  });

  testWidgets('book-recipe-exchange: another chapter can be chosen', (tester) async {
    final results = await _open(tester, initialBookId: 'cocina');
    await tester.tap(find.byKey(ImportRecipeDialog.chapterFieldKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Arroces').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Importar'));
    await tester.pumpAndSettle();
    expect(results.single?.chapterId, 'arroces');
  });

  testWidgets('book-recipe-exchange: cancelling returns nothing', (tester) async {
    final results = await _open(tester, initialBookId: 'cocina');
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(results.single, isNull);
  });
}
