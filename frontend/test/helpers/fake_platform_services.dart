import 'dart:async';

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
  final List<String?> pathQueue = [];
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

  @override
  Future<String?> pickFilePath(List<XTypeGroup> types) async =>
      pathQueue.isEmpty ? null : pathQueue.removeAt(0);

  /// Paths the app asked to delete after an import.
  final List<String> deletedCopies = [];

  @override
  Future<void> deletePickedCopy(String path) async => deletedCopies.add(path);

  /// File names the app suggested to the save dialog, in order.
  final List<String> suggestedNames = [];

  /// Pops [exportPathQueue] (null or empty = cancelled), writes the export
  /// there and returns that path as the location shown to the user.
  @override
  Future<String?> saveExport(
    String suggestedName,
    List<XTypeGroup> types,
    Future<void> Function(String path) write,
  ) async {
    suggestedNames.add(suggestedName);
    final path = exportPathQueue.isEmpty ? null : exportPathQueue.removeAt(0);
    if (path == null) return null;
    await write(path);
    return path;
  }

  @override
  Future<String?> pickDirectory() async =>
      directoryQueue.isEmpty ? null : directoryQueue.removeAt(0);

  @override
  Future<void> openInOs(String path) async => openedPaths.add(path);

  final _opened = StreamController<void>.broadcast();

  /// Items opened from the OS, not yet taken by the app.
  final List<String> openedQueue = [];

  /// Items the app asked to copy locally, in order.
  final List<String> copiedOpened = [];

  /// Acts as if the OS handed [items] to the app (double-click, "Open with").
  void deliverOpened(List<String> items) {
    openedQueue.addAll(items);
    _opened.add(null);
  }

  @override
  Stream<void> get openedFiles => _opened.stream;

  @override
  Future<List<String>> takeOpenedFiles() async {
    final items = List<String>.of(openedQueue);
    openedQueue.clear();
    return items;
  }

  @override
  Future<String> localCopyOfOpened(String item) async {
    copiedOpened.add(item);
    return item;
  }
}
