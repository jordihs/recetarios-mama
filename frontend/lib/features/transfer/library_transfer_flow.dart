import 'dart:io' show Platform;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:recetarios/app/providers.dart';
import 'package:recetarios/data/local/archive_service.dart';
import 'package:recetarios/features/books/book_list_screen.dart';
import 'package:recetarios/l10n/app_localizations.dart';

const _archiveTypeGroup =
    XTypeGroup(label: 'Biblioteca de recetarios', extensions: ['recetarios']);

Future<void> exportLibraryFlow(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;

  String? savePath;
  if (Platform.isAndroid) {
    // file_selector doesn't support getSaveLocation on Android.
    // Write to the app's external files dir, accessible via USB file transfer.
    final ext = await getExternalStorageDirectory();
    final dir = ext ?? await getApplicationDocumentsDirectory();
    savePath = p.join(dir.path, 'biblioteca.recetarios');
  } else {
    final location = await getSaveLocation(
      suggestedName: 'biblioteca.recetarios',
      acceptedTypeGroups: const [_archiveTypeGroup],
    );
    savePath = location?.path;
  }

  if (savePath == null || !context.mounted) return;

  try {
    await ref.read(archiveServiceProvider).export(savePath);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.exportLibraryDone(savePath))));
    }
  } on ArchiveException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}

Future<void> importLibraryFlow(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  final file = await openFile(acceptedTypeGroups: const [_archiveTypeGroup]);
  if (file == null || !context.mounted) return;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l10n.importLibraryConfirmTitle),
      content: Text(l10n.importLibraryConfirmBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.accept),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  try {
    // readAsBytes() handles both real paths and Android content URIs.
    final bytes = await file.readAsBytes();
    await ref.read(archiveServiceProvider).importReplace(bytes);
    ref.invalidate(bookListProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.importLibraryDone)));
    }
  } on ArchiveException catch (e) {
    if (context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.errorTitle),
          content: Text(e.message),
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.accept),
            ),
          ],
        ),
      );
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}
