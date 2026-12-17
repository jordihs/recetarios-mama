import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Every call the app makes into OS dialogs and the OS file opener goes
/// through [PlatformServices.instance], so integration tests can replace it
/// with a fake that returns scripted files and records what would have been
/// opened. The default implementation is a thin pass-through with no logic of
/// its own beyond the Android save flow ([AndroidExportSaver]).
abstract class PlatformServices {
  static PlatformServices instance = _OsPlatformServices();

  /// Restores the real implementation (call in test tearDown).
  @visibleForTesting
  static void reset() => instance = _OsPlatformServices();

  /// Lets the user pick one file of [types]; returns its bytes, or null if
  /// cancelled. Returning bytes (not a path) also covers Android content URIs.
  Future<Uint8List?> pickFileBytes(List<XTypeGroup> types);

  /// Lets the user pick one file of [types] to import; returns the path of a
  /// readable local file, or null if cancelled. Unlike [pickFileBytes] it never
  /// loads the file into memory (libraries can be 150 MB). On Android the path
  /// is a temporary copy in the app cache; delete it with [deletePickedCopy]
  /// when done.
  Future<String?> pickFilePath(List<XTypeGroup> types);

  /// Deletes [path] if it is a temporary copy made by [pickFilePath]; real
  /// files picked on desktop are left alone.
  Future<void> deletePickedCopy(String path);

  /// Saves an export (library, book or recipe) named [suggestedName] where the
  /// user chooses: a save dialog on desktop, the system save dialog opening in
  /// Documents on Android (straight into Documents if there is none — never a
  /// private folder). [write] writes the file at the path it is given.
  /// Returns where it was saved, for the confirmation message, or null if the
  /// user cancelled. Throws [DocumentsUnwritableException] if Android could
  /// not write to Documents.
  Future<String?> saveExport(
    String suggestedName,
    List<XTypeGroup> types,
    Future<void> Function(String path) write,
  );

  /// Lets the user pick a folder; null if cancelled.
  Future<String?> pickDirectory();

  /// Asks the OS to open [path] with its default application.
  Future<void> openInOs(String path);

  /// Fires when files opened from the OS (double-click on Windows, "Open
  /// with" on Android) are waiting in [takeOpenedFiles].
  Stream<void> get openedFiles;

  /// Returns and forgets the files opened from the OS so far: paths on
  /// Windows, content URIs on Android; empty elsewhere.
  Future<List<String>> takeOpenedFiles();

  /// A readable local path for an item from [takeOpenedFiles]: the path
  /// itself on Windows; on Android a copy in the app cache, made a buffer at
  /// a time (delete it with [deletePickedCopy]).
  Future<String> localCopyOfOpened(String item);
}

/// Android could not save an export to the shared Documents folder (no save
/// dialog, and writing Documents directly failed or was not permitted).
class DocumentsUnwritableException implements Exception {
  const DocumentsUnwritableException([this.detail]);
  final String? detail;
  @override
  String toString() => 'DocumentsUnwritableException: $detail';
}

/// Android export saving through the `recetarios/export` channel of
/// `MainActivity`: the system save dialog (Storage Access Framework) opening
/// in Documents; without one, straight into Documents. The export is written
/// to a temp file first, then copied into the chosen document.
class AndroidExportSaver {
  AndroidExportSaver({
    this.channel = const MethodChannel('recetarios/export'),
    Future<Directory> Function()? tempDir,
  }) : _tempDir = tempDir ?? getTemporaryDirectory;

  final MethodChannel channel;
  final Future<Directory> Function() _tempDir;

  /// Test hook: act as if the device had no save dialog, so Patrol can drive
  /// the real "straight into Documents" path.
  @visibleForTesting
  static bool simulateNoDialog = false;

  /// The system document picker for imports: the picked document is copied,
  /// a buffer at a time, into the app cache; returns that copy's path, or
  /// null if cancelled.
  Future<String?> openDocument() => channel.invokeMethod<String>('openDocument');

  Future<String?> save(String name, Future<void> Function(String path) write) async {
    String? uri;
    var noDialog = simulateNoDialog;
    if (!noDialog) {
      try {
        // Asked first, so cancelling costs nothing.
        uri = await channel.invokeMethod<String>('createDocument', {'name': name});
        if (uri == null) return null;
      } on PlatformException catch (e) {
        if (e.code != 'no_dialog') rethrow;
        noDialog = true;
      }
    }

    final dir = Directory(p.join((await _tempDir()).path, 'export'));
    await dir.create(recursive: true);
    final temp = p.join(dir.path, name);
    try {
      if (noDialog) {
        await write(temp);
        try {
          return await channel.invokeMethod<String>(
            'saveToDocuments',
            {'name': name, 'source': temp},
          );
        } on PlatformException catch (e) {
          throw DocumentsUnwritableException(e.message ?? e.code);
        }
      }
      try {
        await write(temp);
        return await channel.invokeMethod<String>('writeDocument', {'uri': uri, 'source': temp});
      } catch (_) {
        // Leave no empty document behind.
        try {
          await channel.invokeMethod<void>('deleteDocument', {'uri': uri});
        } catch (_) {}
        rethrow;
      }
    } finally {
      final f = File(temp);
      if (f.existsSync()) await f.delete();
    }
  }
}

class _OsPlatformServices implements PlatformServices {
  _OsPlatformServices();

  final _android = AndroidExportSaver();

  /// Files opened from the OS (runner `FlutterWindow` on Windows,
  /// `MainActivity` on Android): the native side queues them and signals
  /// `pending`; `take` returns the queue, `copy` (Android) copies a URI.
  static const _openChannel = MethodChannel('recetarios/open');
  static bool get _opensFiles => Platform.isWindows || Platform.isAndroid;
  StreamController<void>? _opened;

  @override
  Future<Uint8List?> pickFileBytes(List<XTypeGroup> types) async {
    final file = await openFile(acceptedTypeGroups: types);
    return file?.readAsBytes();
  }

  @override
  Future<String?> pickFilePath(List<XTypeGroup> types) async {
    if (Platform.isAndroid) return _android.openDocument();
    return (await openFile(acceptedTypeGroups: types))?.path;
  }

  @override
  Future<void> deletePickedCopy(String path) async {
    if (!Platform.isAndroid) return;
    final f = File(path);
    if (f.existsSync()) await f.delete();
  }

  @override
  Future<String?> saveExport(
    String suggestedName,
    List<XTypeGroup> types,
    Future<void> Function(String path) write,
  ) async {
    if (Platform.isAndroid) return _android.save(suggestedName, write);
    final location =
        await getSaveLocation(suggestedName: suggestedName, acceptedTypeGroups: types);
    if (location == null) return null;
    await write(location.path);
    return location.path;
  }

  @override
  Future<String?> pickDirectory() => getDirectoryPath();

  @override
  Future<void> openInOs(String path) async {
    await OpenFilex.open(path);
  }

  @override
  Stream<void> get openedFiles {
    if (_opened == null) {
      _opened = StreamController<void>.broadcast();
      if (_opensFiles) {
        _openChannel.setMethodCallHandler((call) async {
          if (call.method == 'pending') _opened!.add(null);
        });
      }
    }
    return _opened!.stream;
  }

  @override
  Future<List<String>> takeOpenedFiles() async {
    if (!_opensFiles) return const [];
    try {
      return await _openChannel.invokeListMethod<String>('take') ?? const [];
    } on MissingPluginException {
      return const [];
    }
  }

  @override
  Future<String> localCopyOfOpened(String item) async {
    if (!Platform.isAndroid) return item;
    final path = await _openChannel.invokeMethod<String>('copy', {'uri': item});
    if (path == null) throw const FileSystemException('No se ha podido leer el archivo');
    return path;
  }
}
