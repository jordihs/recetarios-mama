import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:recetarios/app/platform_services.dart';
import 'package:recetarios/app/providers.dart';
import 'package:recetarios/data/local/archive_service.dart';
import 'package:recetarios/features/books/book_list_screen.dart';
import 'package:recetarios/l10n/app_localizations.dart';

const _archiveTypeGroup =
    XTypeGroup(label: 'Biblioteca de recetarios', extensions: ['recetarios']);

Future<void> exportLibraryFlow(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;

  try {
    final saved = await PlatformServices.instance.saveExport(
      'biblioteca.recetarios',
      const [_archiveTypeGroup],
      (path) => ref.read(archiveServiceProvider).export(path),
    );
    if (saved != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.exportLibraryDone(saved))));
    }
  } on ArchiveException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  } on DocumentsUnwritableException {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.documentsUnwritable)));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
}

Future<void> importLibraryFlow(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context)!;
  // Picked as bytes, which also works for Android content URIs.
  final bytes = await PlatformServices.instance.pickFileBytes(const [_archiveTypeGroup]);
  if (bytes == null || !context.mounted) return;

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
