// Files opened from the operating system: a double-click in Explorer, or
// "Open with" on Android (openspec/specs/app-platform: "Opening a file runs
// its import"). The native side queues them (PlatformServices.openedFiles);
// this widget takes them one at a time, finds out what each one is from its
// content, and runs that kind's usual import over whatever screen is open.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:recetarios/app/platform_services.dart';
import 'package:recetarios/data/local/file_kind.dart';
import 'package:recetarios/features/transfer/import_progress.dart';
import 'package:recetarios/features/transfer/item_transfer_flow.dart';
import 'package:recetarios/features/transfer/library_transfer_flow.dart';
import 'package:recetarios/l10n/app_localizations.dart';

class OpenedFilesHandler extends ConsumerStatefulWidget {
  const OpenedFilesHandler({
    super.key,
    required this.router,
    required this.navigatorKey,
    required this.child,
    this.detectKind = detectFileKind,
  });

  final GoRouter router;

  /// The router's root navigator: dialogs are shown in its context, since
  /// this widget sits above it.
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  /// Tests replace it to avoid real file I/O.
  final Future<FileKind> Function(String path) detectKind;

  @override
  ConsumerState<OpenedFilesHandler> createState() => _OpenedFilesHandlerState();
}

class _OpenedFilesHandlerState extends ConsumerState<OpenedFilesHandler> {
  StreamSubscription<void>? _subscription;
  bool _busy = false;
  bool _again = false;

  @override
  void initState() {
    super.initState();
    final platform = PlatformServices.instance;
    _subscription = platform.openedFiles.listen((_) => _drain());
    // Files opened before the app was ready (it was started to open them)
    // are already waiting.
    WidgetsBinding.instance.addPostFrameCallback((_) => _drain());
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  /// Handles every waiting file, one at a time; a signal that arrives while
  /// busy makes the loop take the queue again.
  Future<void> _drain() async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      do {
        _again = false;
        final items = await PlatformServices.instance.takeOpenedFiles();
        for (final item in items) {
          if (!mounted) return;
          await _open(item);
        }
        if (items.isNotEmpty) _again = true;
      } while (_again && mounted);
    } finally {
      _busy = false;
    }
  }

  Future<void> _open(String item) async {
    final context = widget.navigatorKey.currentContext;
    if (context == null) return;
    final l10n = AppLocalizations.of(context)!;
    final platform = PlatformServices.instance;

    final String path;
    final FileKind kind;
    try {
      (path, kind) = await showImportProgress(context, l10n.openingFile, () async {
        final path = await platform.localCopyOfOpened(item);
        return (path, await widget.detectKind(path));
      });
    } catch (e) {
      if (context.mounted) {
        await _showError(context, e is PlatformException ? (e.message ?? e.code) : '$e');
      }
      return;
    }

    try {
      if (!context.mounted) return;
      switch (kind) {
        case FileKind.library:
          // The screen underneath may show a book that no longer exists.
          if (await restoreLibraryFromPath(context, ref, path)) widget.router.go('/books');
        case FileKind.book:
          await importBookFromPath(context, ref, path);
        case FileKind.recipe:
          await importRecipeFromPath(context, ref, path);
        case FileKind.unknown:
          await _showError(context, l10n.fileNotRecognised);
      }
    } finally {
      await platform.deletePickedCopy(path);
    }
  }

  Future<void> _showError(BuildContext context, String message) {
    final l10n = AppLocalizations.of(context)!;
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.errorTitle),
        content: Text(message),
        actions: [
          FilledButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.accept)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
