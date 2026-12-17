import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:recetarios/data/local/file_kind.dart';
import 'package:recetarios/data/local/item_file_service.dart';

import '../helpers/test_database.dart';

void main() {
  late TestDatabaseFixture fix;
  late Directory dir;
  late String libraryPath, bookPath, recipePath;

  setUp(() async {
    fix = await openTestDatabase();
    dir = await Directory.systemTemp.createTemp('file_kind_');
    final files = ItemFileService(fix.db, fix.imageStore, fix.repo);
    final book = await fix.repo.createBook(title: 'Cocina');
    final chapter = await fix.repo.createChapter(book.id, title: 'Arroces');
    final recipe =
        await fix.repo.createRecipe(chapter.id, {'title': 'Paella', 'preparation': 'Sofreír.'});

    libraryPath = p.join(dir.path, 'biblioteca.recetarios');
    bookPath = p.join(dir.path, 'Cocina.libro');
    recipePath = p.join(dir.path, 'Paella.receta');
    await fix.archive.export(libraryPath);
    await files.exportBook(book.id, bookPath);
    await files.exportRecipe(recipe.id, recipePath);
  });
  tearDown(() async {
    await fix.dispose();
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  });

  test('app-platform: Opening a file runs its import (each kind)', () async {
    expect(await detectFileKind(libraryPath), FileKind.library);
    expect(await detectFileKind(bookPath), FileKind.book);
    expect(await detectFileKind(recipePath), FileKind.recipe);
  });

  test('app-platform: Name without extension', () async {
    final renamed = await File(bookPath).copy(p.join(dir.path, 'document-1234'));
    expect(await detectFileKind(renamed.path), FileKind.book);
  });

  test('app-platform: Not an app file', () async {
    final photo = File(p.join(dir.path, 'foto.jpg'))..writeAsBytesSync(List.filled(500, 7));
    expect(await detectFileKind(photo.path), FileKind.unknown);

    final zip = p.join(dir.path, 'otro.zip');
    final bytes = utf8.encode('hola');
    final encoder = ZipFileEncoder()..create(zip);
    encoder.addArchiveFile(ArchiveFile('notas.txt', bytes.length, bytes));
    encoder.closeSync();
    expect(await detectFileKind(zip), FileKind.unknown);

    expect(await detectFileKind(p.join(dir.path, 'no-existe')), FileKind.unknown);
  });
}
