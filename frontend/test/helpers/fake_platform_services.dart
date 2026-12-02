import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';

import 'package:recetarios/app/platform_services.dart';

/// Scriptable stand-in for OS dialogs, used by widget and integration tests.
///
/// Queue what the next picker call should return (null = user cancelled);
/// an empty queue also means "cancelled". Calls to [openInOs] are recorded
/// instead of launching anything.
class FakePlatformServices implements PlatformServices {
  final List<Uint8List?> fileQueue = [];
  final List<String?> exportPathQueue = [];
  final List<String?> directoryQueue = [];
  final List<String> openedPaths = [];

  /// Installs this fake as [PlatformServices.instance]; undo with
  /// [PlatformServices.reset].
  FakePlatformServices install() {
    PlatformServices.instance = this;
    return this;
  }

  @override
  Future<Uint8List?> pickFileBytes(List<XTypeGroup> types) async =>
      fileQueue.isEmpty ? null : fileQueue.removeAt(0);

  /// File names the app suggested to the save dialog, in order.
  final List<String> suggestedNames = [];

  @override
  Future<String?> libraryExportPath(String suggestedName, List<XTypeGroup> types) async {
    suggestedNames.add(suggestedName);
    return exportPathQueue.isEmpty ? null : exportPathQueue.removeAt(0);
  }

  @override
  Future<String?> pickDirectory() async =>
      directoryQueue.isEmpty ? null : directoryQueue.removeAt(0);

  @override
  Future<void> openInOs(String path) async => openedPaths.add(path);
}
