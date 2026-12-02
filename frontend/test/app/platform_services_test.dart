import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:recetarios/app/platform_services.dart';

/// The Android side of `PlatformServices.saveExport`, against a mocked
/// `recetarios/export` channel (the Kotlin side is covered by Patrol).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('recetarios/export');
  late Directory tmp;
  late List<MethodCall> calls;
  late Map<String, Object? Function(MethodCall)> replies;
  late AndroidExportSaver saver;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('export_test');
    calls = [];
    replies = {};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (call) async {
        calls.add(call);
        final reply = replies[call.method];
        if (reply == null) throw MissingPluginException(call.method);
        return reply(call);
      },
    );
    saver = AndroidExportSaver(channel: channel, tempDir: () async => tmp);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    tmp.deleteSync(recursive: true);
  });

  /// Files left in the saver's temp folder.
  List<String> leftovers() {
    final dir = Directory(p.join(tmp.path, 'export'));
    return dir.existsSync() ? dir.listSync().map((e) => e.path).toList() : [];
  }

  test('library-backup: Cancel an export on Android', () async {
    replies['createDocument'] = (_) => null;
    var wrote = false;
    final label = await saver.save('biblioteca.recetarios', (_) async => wrote = true);
    expect(label, isNull);
    expect(wrote, isFalse);
    expect(calls.map((c) => c.method), ['createDocument']);
  });

  test('a save writes a temp file, copies it into the document and returns its label', () async {
    String? copiedFrom;
    String? copiedBytes;
    replies['createDocument'] = (_) => 'content://doc/1';
    replies['writeDocument'] = (call) {
      copiedFrom = call.arguments['source'] as String;
      copiedBytes = File(copiedFrom!).readAsStringSync();
      expect(call.arguments['uri'], 'content://doc/1');
      return 'Documents/Cocina (1).libro';
    };
    final label = await saver.save('Cocina.libro', (path) => File(path).writeAsString('zip'));
    expect(label, 'Documents/Cocina (1).libro');
    expect(calls.first.arguments['name'], 'Cocina.libro');
    expect(p.basename(copiedFrom!), 'Cocina.libro');
    expect(copiedBytes, 'zip');
    expect(leftovers(), isEmpty);
  });

  test('a failing write deletes the created document and rethrows', () async {
    replies['createDocument'] = (_) => 'content://doc/2';
    replies['deleteDocument'] = (_) => null;
    await expectLater(
      saver.save('Paella.receta', (_) async => throw const FileSystemException('disk full')),
      throwsA(isA<FileSystemException>()),
    );
    expect(calls.map((c) => c.method), ['createDocument', 'deleteDocument']);
    expect(calls.last.arguments['uri'], 'content://doc/2');
    expect(leftovers(), isEmpty);
  });

  test('library-backup: No save dialog on Android (Dart side)', () async {
    replies['createDocument'] = (_) => throw PlatformException(code: 'no_dialog');
    replies['saveToDocuments'] = (call) {
      expect(call.arguments['name'], 'biblioteca.recetarios');
      expect(File(call.arguments['source'] as String).readAsStringSync(), 'zip');
      return 'Documents/biblioteca.recetarios';
    };
    final label =
        await saver.save('biblioteca.recetarios', (path) => File(path).writeAsString('zip'));
    expect(label, 'Documents/biblioteca.recetarios');
    expect(calls.map((c) => c.method), ['createDocument', 'saveToDocuments']);
    expect(leftovers(), isEmpty);
  });

  test('no save dialog and Documents not writable: it throws and saves nowhere else', () async {
    replies['createDocument'] = (_) => throw PlatformException(code: 'no_dialog');
    replies['saveToDocuments'] =
        (_) => throw PlatformException(code: 'documents_unwritable', message: 'denied');
    await expectLater(
      saver.save('biblioteca.recetarios', (path) => File(path).writeAsString('zip')),
      throwsA(isA<DocumentsUnwritableException>()),
    );
    expect(calls.map((c) => c.method), ['createDocument', 'saveToDocuments']);
    expect(leftovers(), isEmpty);
  });

  test('openDocument returns the path of the cached copy', () async {
    replies['openDocument'] = (_) => '/data/cache/import/biblioteca.recetarios';
    expect(await saver.openDocument(), '/data/cache/import/biblioteca.recetarios');
    expect(calls.single.method, 'openDocument');
  });

  test('openDocument returns null when the picker is cancelled', () async {
    replies['openDocument'] = (_) => null;
    expect(await saver.openDocument(), isNull);
  });
}
