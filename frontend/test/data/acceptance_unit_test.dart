// Unit-level acceptance tests: one test per spec scenario, named
// '<capability>: <scenario>' after openspec/specs/<capability>/spec.md.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:recetarios/data/local/app_database.dart';

import '../helpers/test_database.dart';

/// Smallest valid GIF (1x1, transparent).
final _gif = Uint8List.fromList([
  0x47, 0x49, 0x46, 0x38, 0x39, 0x61, 0x01, 0x00, 0x01, 0x00, 0x80, 0x00, 0x00, //
  0xff, 0xff, 0xff, 0x00, 0x00, 0x00, 0x21, 0xf9, 0x04, 0x01, 0x00, 0x00, 0x00, //
  0x00, 0x2c, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0x02, 0x02, //
  0x44, 0x01, 0x00, 0x3b,
]);

void main() {
  group('app-platform', () {
    test('app-platform: No network', () {
      // No HTTP/network client package may be a dependency of the app.
      // Normalise line endings: CI checks files out with CRLF on Windows.
      final pubspec = File('pubspec.yaml').readAsStringSync().replaceAll('\r\n', '\n');
      final deps = RegExp(r'^dependencies:\n((?:  .*\n|\n)*)', multiLine: true)
          .firstMatch(pubspec)!
          .group(1)!;
      for (final pkg in ['http', 'dio', 'web_socket_channel', 'grpc', 'firebase_core']) {
        expect(RegExp('^  $pkg:', multiLine: true).hasMatch(deps), isFalse,
            reason: '$pkg would add network access');
      }
      // The release Android build requests no internet permission.
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest.contains('android.permission.INTERNET'), isFalse);
    });

    test('app-platform: Reinstall on Windows', () {
      expect(
        AppDatabase.dataDirFromEnvironment(
          isWindows: true,
          isLinux: false,
          environment: {'LOCALAPPDATA': r'C:\Users\u\AppData\Local'},
        ),
        p.join(r'C:\Users\u\AppData\Local', 'recetarios-mama'),
      );
      // Linux: XDG first, then ~/.local/share.
      expect(
        AppDatabase.dataDirFromEnvironment(
            isWindows: false, isLinux: true, environment: {'XDG_DATA_HOME': '/x'}),
        p.join('/x', 'recetarios-mama'),
      );
      expect(
        AppDatabase.dataDirFromEnvironment(
            isWindows: false, isLinux: true, environment: {'HOME': '/home/u'}),
        p.join('/home/u', '.local', 'share', 'recetarios-mama'),
      );
      // Android: no environment-based folder (app documents folder is used).
      expect(
        AppDatabase.dataDirFromEnvironment(
            isWindows: false, isLinux: false, environment: {'HOME': '/'}),
        isNull,
      );
    });

    test('app-platform: Upgrade to the favorites version', () async {
      final dir = await Directory.systemTemp.createTemp('recetarios_upgrade_');
      addTearDown(() => dir.delete(recursive: true));

      // Build a v2 (pre-favorites) library: current schema minus favorites.
      var db = await AppDatabase.open(dataDir: dir.path);
      final book = await db.db.insert('books', {'id': 'b1', 'title': 'Libro', 'position': 0});
      expect(book, greaterThan(0));
      await db.db.execute('DROP TABLE favorite_recipes');
      await db.db.execute('DROP TABLE favorite_chapters');
      await db.db.execute('PRAGMA user_version = 2');
      await db.close();

      db = await AppDatabase.open(dataDir: dir.path);
      addTearDown(db.close);
      expect((await db.db.rawQuery('PRAGMA user_version')).single.values.single, 3);
      expect((await db.db.query('books')).single['title'], 'Libro');
      expect(await db.db.query('favorite_recipes'), isEmpty);
      expect(await db.db.query('favorite_chapters'), isEmpty);
    });
  });

  group('with test database', () {
    late TestDatabaseFixture fix;
    setUp(() async => fix = await openTestDatabase());
    tearDown(() async => fix.dispose());

    test('content-editing: Same image used twice', () async {
      final a = await fix.imageStore.ingest(_gif);
      final b = await fix.imageStore.ingest(_gif);
      expect(b['hash'], a['hash']);
      final files = Directory(p.join(fix.db.dataDir, 'images')).listSync();
      expect(files.length, 1);
    });

    test('content-editing: GIF cover', () async {
      final result = await fix.imageStore.ingest(_gif);
      expect(result['ext'], 'gif');
      expect(fix.imageStore.pathFor(result['hash'] as String), endsWith('.gif'));
    });

    test('library-backup: Restore clears favorites', () async {
      final book = await fix.repo.createBook(title: 'Libro');
      final ch = await fix.repo.createChapter(book.id, title: 'Cap');
      final r = await fix.repo.createRecipe(ch.id, {'title': 'Tortilla'});
      await fix.repo.addFavoriteRecipe(r.id);
      await fix.repo.addFavoriteChapter(ch.id);

      final out = p.join(fix.db.dataDir, 'backup.recetarios');
      await fix.archive.export(out);
      await fix.archive.importReplace(await File(out).readAsBytes());

      expect(await fix.repo.listFavoriteRecipes(), isEmpty);
      expect(await fix.repo.listFavoriteChapters(), isEmpty);
      // The content itself was restored.
      expect((await fix.repo.listBooks()).single.title, 'Libro');
    });

    test('recipe-search: Accents and case ignored', () async {
      final book = await fix.repo.createBook(title: 'Libro');
      final ch = await fix.repo.createChapter(book.id, title: 'Cap');
      await fix.repo.createRecipe(ch.id, {'title': 'Champiñones al ajillo'});
      await fix.repo.createRecipe(ch.id, {'title': 'Paella'});

      expect((await fix.repo.search('champinones')).single.title, 'Champiñones al ajillo');
      expect((await fix.repo.search('CHAMPIÑONES')).single.title, 'Champiñones al ajillo');
      expect((await fix.repo.search('PAELLA')).single.title, 'Paella');
    });
  });
}

