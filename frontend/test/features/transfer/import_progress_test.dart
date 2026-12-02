import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'package:recetarios/app/platform_services.dart';
import 'package:recetarios/app/providers.dart';
import 'package:recetarios/data/local/archive_service.dart';
import 'package:recetarios/data/local/item_file_service.dart';
import 'package:recetarios/features/books/book_list_screen.dart';
import 'package:recetarios/features/transfer/item_transfer_flow.dart';
import 'package:recetarios/features/transfer/library_transfer_flow.dart';
import 'package:recetarios/l10n/app_localizations.dart';

import '../../helpers/fake_platform_services.dart';

class _FakeArchive implements ArchiveService {
  final gate = Completer<void>();
  String? importedPath;
  @override
  Future<void> importReplace(String path) {
    importedPath = path;
    return gate.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeItemFiles implements ItemFileService {
  final reading = Completer<BookFile>();
  final importing = Completer<String>();
  @override
  Future<BookFile> readBookFile(String path) => reading.future;
  @override
  Future<String?> findBook(BookFile file) async => 'existing';
  @override
  Future<String> importBook(BookFile file, {String? replaceBookId}) => importing.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _app(List<Override> overrides, Future<void> Function(BuildContext, WidgetRef) flow) =>
    ProviderScope(
      overrides: [
        bookListProvider.overrideWith((ref) async => const []),
        ...overrides,
      ],
      child: MaterialApp(
        locale: const Locale('es'),
        supportedLocales: const [Locale('es')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) => TextButton(
              onPressed: () => flow(context, ref),
              child: const Text('importar'),
            ),
          ),
        ),
      ),
    );

/// The spinner dialog is up and survives a tap outside and a back press.
Future<void> _expectUndismissableSpinner(WidgetTester tester, String label) async {
  expect(find.byType(CircularProgressIndicator), findsOneWidget);
  expect(find.text(label), findsOneWidget);
  await tester.tapAt(const Offset(5, 5));
  await tester.binding.handlePopRoute();
  await tester.pump(const Duration(milliseconds: 300));
  expect(find.text(label), findsOneWidget);
}

void main() {
  late FakePlatformServices platform;
  setUp(() => platform = FakePlatformServices().install()..pathQueue.add('/tmp/x'));
  tearDown(PlatformServices.reset);

  for (final fails in [false, true]) {
    testWidgets('library-backup: Progress while restoring${fails ? ' (failure)' : ''}',
        (tester) async {
      final archive = _FakeArchive();
      await tester.pumpWidget(
          _app([archiveServiceProvider.overrideWithValue(archive)], importLibraryFlow));
      await tester.tap(find.text('importar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aceptar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await _expectUndismissableSpinner(tester, 'Importando biblioteca…');
      expect(archive.importedPath, '/tmp/x');

      if (fails) {
        archive.gate.completeError(ArchiveException('archive_invalid', 'Archivo dañado'));
      } else {
        archive.gate.complete();
      }
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text(fails ? 'Archivo dañado' : 'Biblioteca importada correctamente'),
          findsOneWidget);
      if (fails) {
        await tester.tap(find.text('Aceptar'));
        await tester.pumpAndSettle();
      }
      expect(platform.deletedCopies, ['/tmp/x']);
    });
  }

  testWidgets('book-recipe-exchange: Progress while importing a book', (tester) async {
    final files = _FakeItemFiles();
    await tester.pumpWidget(
        _app([itemFileServiceProvider.overrideWithValue(files)], importBookFileFlow));
    await tester.tap(find.text('importar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Reading the file.
    await _expectUndismissableSpinner(tester, 'Importando libro…');
    files.reading.complete(BookFile.forTest({'id': 'b1', 'title': 'Cocina'}));
    await tester.pumpAndSettle();

    // The question is never under a spinner.
    expect(find.text('Ya tienes el libro «Cocina»'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.tap(find.text('Conservar ambos'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Adding the book.
    await _expectUndismissableSpinner(tester, 'Importando libro…');
    files.importing.complete('new-id');
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Libro importado'), findsOneWidget);
    expect(platform.deletedCopies, ['/tmp/x']);
  });
}
