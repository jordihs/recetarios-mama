import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:recetarios/app/platform_services.dart';
import 'package:recetarios/app/providers.dart';
import 'package:recetarios/data/local/archive_service.dart';
import 'package:recetarios/data/local/file_kind.dart';
import 'package:recetarios/data/local/item_file_service.dart';
import 'package:recetarios/features/books/book_list_screen.dart';
import 'package:recetarios/features/transfer/opened_files.dart';
import 'package:recetarios/l10n/app_localizations.dart';

import '../../helpers/fake_platform_services.dart';

class _FakeArchive implements ArchiveService {
  final imported = <String>[];
  @override
  Future<void> importReplace(String path) async => imported.add(path);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeItemFiles implements ItemFileService {
  final readBooks = <String>[];
  final readRecipes = <String>[];
  final importing = <Completer<String>>[];

  @override
  Future<BookFile> readBookFile(String path) async {
    readBooks.add(path);
    return BookFile.forTest({'id': path, 'title': path});
  }

  @override
  Future<String?> findBook(BookFile file) async => null;

  @override
  Future<String> importBook(BookFile file, {String? replaceBookId}) {
    final c = Completer<String>();
    importing.add(c);
    return c.future;
  }

  @override
  Future<RecipeFile> readRecipeFile(String path) async {
    readRecipes.add(path);
    throw ArchiveException('archive_invalid', 'Receta rota');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _kinds = {
  'biblioteca.recetarios': FileKind.library,
  'cocina.libro': FileKind.book,
  'postres.libro': FileKind.book,
  'paella.receta': FileKind.recipe,
  'foto.jpg': FileKind.unknown,
};

void main() {
  late FakePlatformServices platform;
  late _FakeArchive archive;
  late _FakeItemFiles files;
  late GoRouter router;

  setUp(() {
    platform = FakePlatformServices().install();
    archive = _FakeArchive();
    files = _FakeItemFiles();
  });
  tearDown(PlatformServices.reset);

  Future<void> pumpApp(WidgetTester tester, {bool settle = true}) async {
    final key = GlobalKey<NavigatorState>();
    router = GoRouter(
      navigatorKey: key,
      initialLocation: '/books',
      routes: [
        GoRoute(path: '/books', builder: (_, _) => const Scaffold(body: Text('lista'))),
        GoRoute(path: '/books/:id', builder: (_, _) => const Scaffold(body: Text('libro'))),
      ],
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        bookListProvider.overrideWith((ref) async => const []),
        archiveServiceProvider.overrideWithValue(archive),
        itemFileServiceProvider.overrideWithValue(files),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        locale: const Locale('es'),
        supportedLocales: const [Locale('es')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => OpenedFilesHandler(
          router: router,
          navigatorKey: key,
          detectKind: (path) async => _kinds[path]!,
          child: child!,
        ),
      ),
    ));
    if (settle) await tester.pumpAndSettle();
  }

  testWidgets('app-platform: Open a library', (tester) async {
    await pumpApp(tester);
    platform.deliverOpened(['biblioteca.recetarios']);
    await tester.pumpAndSettle();

    expect(find.text('Reemplazar toda la biblioteca'), findsOneWidget);
    expect(archive.imported, isEmpty, reason: 'nothing happens before "Aceptar"');
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();

    expect(archive.imported, ['biblioteca.recetarios']);
    expect(find.text('Biblioteca importada correctamente'), findsOneWidget);
    expect(platform.copiedOpened, ['biblioteca.recetarios']);
    expect(platform.deletedCopies, ['biblioteca.recetarios']);
  });

  testWidgets('app-platform: Open a library (cancelled)', (tester) async {
    await pumpApp(tester);
    platform.deliverOpened(['biblioteca.recetarios']);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(archive.imported, isEmpty);
    expect(platform.deletedCopies, ['biblioteca.recetarios']);
  });

  testWidgets('app-platform: Restore while viewing a book', (tester) async {
    await pumpApp(tester);
    router.go('/books/b1');
    await tester.pumpAndSettle();
    expect(find.text('libro'), findsOneWidget);

    platform.deliverOpened(['biblioteca.recetarios']);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();

    expect(find.text('lista'), findsOneWidget);
    expect(find.text('libro'), findsNothing);
  });

  testWidgets('app-platform: Opening a file runs its import (book, one file at a time)',
      (tester) async {
    await pumpApp(tester);
    platform.deliverOpened(['cocina.libro', 'postres.libro']);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(files.readBooks, ['cocina.libro']);
    expect(find.text('Importando libro…'), findsOneWidget);
    files.importing.single.complete('id1');
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(files.readBooks, ['cocina.libro', 'postres.libro'],
        reason: 'the second file waits for the first');
    files.importing.last.complete('id2');
    await tester.pumpAndSettle();
    expect(find.text('Libro importado'), findsOneWidget);
    expect(platform.deletedCopies, ['cocina.libro', 'postres.libro']);
  });

  testWidgets('app-platform: Opening a file runs its import (recipe)', (tester) async {
    await pumpApp(tester);
    platform.deliverOpened(['paella.receta']);
    await tester.pumpAndSettle();

    expect(files.readRecipes, ['paella.receta']);
    expect(find.text('Receta rota'), findsOneWidget);
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(platform.deletedCopies, ['paella.receta']);
  });

  testWidgets('app-platform: Not an app file', (tester) async {
    await pumpApp(tester);
    platform.deliverOpened(['foto.jpg']);
    await tester.pumpAndSettle();

    expect(find.text('El archivo no es de Recetarios de Mamá.'), findsOneWidget);
    await tester.tap(find.text('Aceptar'));
    await tester.pumpAndSettle();
    expect(archive.imported, isEmpty);
    expect(files.readBooks, isEmpty);
    expect(files.readRecipes, isEmpty);
    expect(platform.deletedCopies, ['foto.jpg']);
  });

  testWidgets('app-platform: files opened before the app was ready', (tester) async {
    platform.openedQueue.add('cocina.libro');
    await pumpApp(tester, settle: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(files.readBooks, ['cocina.libro']);
    files.importing.single.complete('id1');
    await tester.pumpAndSettle();
  });
}
