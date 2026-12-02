import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import '../helpers/test_database.dart';

void main() {
  late TestDatabaseFixture fix;
  setUp(() async => fix = await openTestDatabase());
  tearDown(() async => fix.dispose());

  Future<Map<String, Object?>> stored(String hash) async =>
      (await fix.db.db.query('images', where: 'hash = ?', whereArgs: [hash])).single;

  test('app-platform: Restore a large library on Android (image sizes from headers)', () async {
    final jpeg = img.encodeJpg(img.Image(width: 640, height: 480));
    final png = img.encodePng(img.Image(width: 30, height: 20));
    final notImage = Uint8List.fromList(utf8.encode('no es una imagen'));

    final j = await fix.imageStore.ingest(jpeg);
    final g = await fix.imageStore.ingest(png);
    final n = await fix.imageStore.ingest(notImage);

    expect([(await stored(j['hash']))['width'], (await stored(j['hash']))['height']], [640, 480]);
    expect([(await stored(g['hash']))['width'], (await stored(g['hash']))['height']], [30, 20]);
    expect([(await stored(n['hash']))['width'], (await stored(n['hash']))['height']], [null, null]);
  });

  test('app-platform: Restore a large library on Android (streamed)', () async {
    // ~40 MB of incompressible "images", stored in a ZIP on disk.
    const count = 200;
    const size = 200 * 1024;
    final dir = await Directory.systemTemp.createTemp('large_restore_');
    addTearDown(() async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
    final path = p.join(dir.path, 'grande.recetarios');
    final rnd = Random(1);
    final manifest = utf8.encode(jsonEncode({
      'format_version': 2,
      'books': [
        {'id': 'b1', 'title': 'Grande', 'position': 0, 'chapters': []},
      ],
    }));
    final encoder = ZipFileEncoder()..create(path, level: 0);
    encoder.addArchiveFile(ArchiveFile('library.json', manifest.length, manifest));
    for (var i = 0; i < count; i++) {
      final bytes = Uint8List(size);
      for (var k = 0; k < size; k++) {
        bytes[k] = rnd.nextInt(256);
      }
      encoder.addArchiveFile(ArchiveFile('images/img$i.jpg', size, bytes));
    }
    encoder.closeSync();
    final archiveSize = File(path).lengthSync();

    final before = ProcessInfo.currentRss;
    await fix.archive.importReplace(path);
    final grown = ProcessInfo.currentRss - before;

    expect((await fix.repo.listBooks()).map((b) => b.title), ['Grande']);
    expect(await fix.db.db.query('images'), hasLength(count));
    expect(grown, lessThan(archiveSize),
        reason: 'the restore must not hold the whole archive in memory');
  });
}
