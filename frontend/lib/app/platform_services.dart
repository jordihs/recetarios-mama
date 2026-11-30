import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Every call the app makes into OS dialogs and the OS file opener goes
/// through [PlatformServices.instance], so integration tests can replace it
/// with a fake that returns scripted files and records what would have been
/// opened. The default implementation is a thin pass-through with no logic of
/// its own.
abstract class PlatformServices {
  static PlatformServices instance = const _OsPlatformServices();

  /// Restores the real implementation (call in test tearDown).
  @visibleForTesting
  static void reset() => instance = const _OsPlatformServices();

  /// Lets the user pick one file of [types]; returns its bytes, or null if
  /// cancelled. Returning bytes (not a path) also covers Android content URIs.
  Future<Uint8List?> pickFileBytes(List<XTypeGroup> types);

  /// Where to write a full library export named [suggestedName]: a save
  /// dialog on desktop; the app's external files folder on Android.
  /// Null if the user cancelled.
  Future<String?> libraryExportPath(String suggestedName, List<XTypeGroup> types);

  /// Lets the user pick a folder; null if cancelled.
  Future<String?> pickDirectory();

  /// Asks the OS to open [path] with its default application.
  Future<void> openInOs(String path);
}

class _OsPlatformServices implements PlatformServices {
  const _OsPlatformServices();

  @override
  Future<Uint8List?> pickFileBytes(List<XTypeGroup> types) async {
    final file = await openFile(acceptedTypeGroups: types);
    return file?.readAsBytes();
  }

  @override
  Future<String?> libraryExportPath(String suggestedName, List<XTypeGroup> types) async {
    if (Platform.isAndroid) {
      // file_selector doesn't support getSaveLocation on Android.
      // Write to the app's external files dir, accessible via USB file transfer.
      final ext = await getExternalStorageDirectory();
      final dir = ext ?? await getApplicationDocumentsDirectory();
      return p.join(dir.path, suggestedName);
    }
    final location =
        await getSaveLocation(suggestedName: suggestedName, acceptedTypeGroups: types);
    return location?.path;
  }

  @override
  Future<String?> pickDirectory() => getDirectoryPath();

  @override
  Future<void> openInOs(String path) async {
    await OpenFilex.open(path);
  }
}
