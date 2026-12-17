// Android suite (run on an emulator or device with Patrol):
//   adb push ../database/biblioteca.recetarios /sdcard/Download/
//   adb push patrol_test/Paella.receta /sdcard/Download/
//   patrol test -t patrol_test/android_test.dart
// Only the document-picker tests: add --tags picker.
// Covers what only fails on Android: the system document picker (content
// URIs), a full library restore with SQLite on Android, search and PDF
// generation on the device, and the system save dialog for exports
// (they land in the shared Documents folder).
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'package:recetarios/app/platform_services.dart';

import '../integration_test/harness.dart';

/// Real OS services, except that "open in OS" is recorded instead of
/// launching a PDF viewer.
class _RecordOpen implements PlatformServices {
  _RecordOpen(this._real);
  final PlatformServices _real;
  final opened = <String>[];
  @override
  Future<Uint8List?> pickFileBytes(List<XTypeGroup> types) => _real.pickFileBytes(types);
  @override
  Future<String?> pickFilePath(List<XTypeGroup> types) => _real.pickFilePath(types);
  @override
  Future<void> deletePickedCopy(String path) => _real.deletePickedCopy(path);
  @override
  Future<String?> saveExport(
    String name,
    List<XTypeGroup> types,
    Future<void> Function(String path) write,
  ) =>
      _real.saveExport(name, types, write);
  @override
  Future<String?> pickDirectory() => _real.pickDirectory();
  @override
  Future<void> openInOs(String path) async => opened.add(path);
  @override
  Stream<void> get openedFiles => _real.openedFiles;
  @override
  Future<List<String>> takeOpenedFiles() => _real.takeOpenedFiles();
  @override
  Future<String> localCopyOfOpened(String item) => _real.localCopyOfOpened(item);
}

void main() {
  patrolTest(
      'library-backup: Pick from Downloads on Android + app-platform: Restore on Android',
      tags: ['picker'], ($) async {
    final h = await AppHarness.start($.tester, realPlatform: true);
    final record = _RecordOpen(PlatformServices.instance);
    PlatformServices.instance = record;

    // Restore the real library through Android's document picker.
    await h.openAppBarMenu();
    await h.tapText('Importar biblioteca');
    final android = $.platform.android;
    try {
      await android.waitUntilVisible(AndroidSelector(text: 'biblioteca.recetarios'),
          timeout: const Duration(seconds: 5));
    } catch (_) {
      // The picker opened elsewhere (e.g. Recent): go to Downloads.
      await android.tap(AndroidSelector(contentDescription: 'Show roots'));
      await android.tap(AndroidSelector(text: 'Downloads'));
    }
    await android.tap(AndroidSelector(text: 'biblioteca.recetarios'));
    await h.tapText('Aceptar');
    await h.waitFor(find.text('Biblioteca importada correctamente'),
        timeout: const Duration(seconds: 90));
    await h.reveal(find.text('LAS RECETAS DE MAMA'));

    // The restored recipes are searchable (FTS rebuilt on Android).
    await h.tapTooltip('Buscar');
    await h.enterText(find.byType(TextField), 'Bayona');
    await $.tester.testTextInput.receiveAction(TextInputAction.search);
    await h.tapText('Tortilla al estilo de Bayona');

    // A recipe PDF is generated on the device.
    await h.openAppBarMenu();
    await h.tapText('Imprimir');
    await h.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Imprimir')));
    await h.waitFor(find.textContaining('PDF guardado en'), timeout: const Duration(seconds: 30));
    expect(record.opened, hasLength(1));
    expect(File(record.opened.single).existsSync(), isTrue);
  });

  patrolTest('library-backup: Export on Android', ($) async {
    final h = await AppHarness.start($.tester, realPlatform: true);
    await h.repo.createBook(title: 'Libro');
    await h.restart();

    await h.openAppBarMenu();
    await _startExport(h, find.text('Exportar biblioteca'));
    await _acceptSaveDialog($);
    final label = await _shownLabel(h, 'Biblioteca exportada en ');
    expect(label, matches(RegExp(r'^Documents/biblioteca( \(\d+\))?\.recetarios$')));
  });

  patrolTest('library-backup: Cancel an export on Android', ($) async {
    final h = await AppHarness.start($.tester, realPlatform: true);
    await h.openAppBarMenu();
    await _startExport(h, find.text('Exportar biblioteca'));
    await $.platform.android
        .waitUntilVisible(_saveButton, timeout: const Duration(seconds: 10));
    // Back first walks up the folders the dialog opened in; press it until
    // the dialog is gone.
    for (var i = 0; i < 5; i++) {
      await $.platform.android.pressBack();
      try {
        await $.platform.android
            .waitUntilVisible(_saveButton, timeout: const Duration(seconds: 2));
      } catch (_) {
        break;
      }
    }
    await h.settle();
    await Future<void>.delayed(const Duration(seconds: 2));
    await h.settle();
    expect(find.textContaining('Biblioteca exportada en'), findsNothing);
  });

  patrolTest('library-backup: No save dialog on Android', ($) async {
    final h = await AppHarness.start($.tester, realPlatform: true);
    // patrol_test/ is not a test directory to the analyzer.
    // ignore: invalid_use_of_visible_for_testing_member
    AndroidExportSaver.simulateNoDialog = true;
    // ignore: invalid_use_of_visible_for_testing_member
    addTearDown(() => AndroidExportSaver.simulateNoDialog = false);

    await h.openAppBarMenu();
    await _startExport(h, find.text('Exportar biblioteca'));
    // Android 9 and earlier ask for storage permission first. Polled briefly
    // so the confirmation (a 4 s snackbar) isn't missed meanwhile.
    final mobile = $.platform.mobile;
    final end = DateTime.now().add(const Duration(seconds: 30));
    while (find.textContaining('Biblioteca exportada en ').evaluate().isEmpty &&
        DateTime.now().isBefore(end)) {
      if (await mobile.isPermissionDialogVisible(timeout: const Duration(milliseconds: 500))) {
        await mobile.grantPermissionWhenInUse();
      }
      await h.tester.pump(const Duration(milliseconds: 100));
    }
    final label = await _shownLabel(h, 'Biblioteca exportada en ');
    expect(label, matches(RegExp(r'^Documents/biblioteca( \(\d+\))?\.recetarios$')));
  });

  patrolTest(
      'book-recipe-exchange: Export a book on Android + Name already taken on Android',
      ($) async {
    final h = await AppHarness.start($.tester, realPlatform: true);
    final book = await h.repo.createBook(title: 'Cocina');
    await h.repo.createChapter(book.id, title: 'Arroces');
    await h.restart();

    Future<String> export() async {
      await h.openCardMenu('Cocina');
      await _startExport(h, find.text('Exportar libro (.libro)'));
      await _acceptSaveDialog($);
      final label = await _shownLabel(h, 'Libro exportado en ');
      // Let the snackbar go, so the next export's message is the only one.
      ScaffoldMessenger.of(h.tester.element(find.byType(Scaffold).first)).clearSnackBars();
      await h.settle();
      return label;
    }

    final first = await export();
    expect(first, matches(RegExp(r'^Documents/Cocina( \(\d+\))?\.libro$')));

    // The same name again: the first file stays, the second is numbered.
    final second = await export();
    expect(second, isNot(first));
    expect(second, matches(RegExp(r'^Documents/Cocina \(\d+\)\.libro$')));
  });

  patrolTest('book-recipe-exchange: Export a recipe on Android', ($) async {
    final h = await AppHarness.start($.tester, realPlatform: true);
    final book = await h.repo.createBook(title: 'Cocina');
    final arroces = await h.repo.createChapter(book.id, title: 'Arroces');
    await h.repo.createRecipe(arroces.id, {'title': 'Paella'});
    await h.restart();

    await h.tapText('Cocina');
    await h.tapText('Arroces');
    await h.tapText('Paella');
    await h.openAppBarMenu();
    await _startExport(h, find.text('Exportar receta'));
    await _acceptSaveDialog($);
    final label = await _shownLabel(h, 'Receta exportada en ');
    expect(label, matches(RegExp(r'^Documents/Paella( \(\d+\))?\.receta$')));
  });

  patrolTest('book-recipe-exchange: Pick a recipe from Downloads on Android', tags: ['picker'],
      ($) async {
    // Needs Paella.receta (from Cocina › Arroces › Paellas) in Downloads; see
    // the README. This library has the book and chapter, built separately.
    final h = await AppHarness.start($.tester, realPlatform: true);
    final book = await h.repo.createBook(title: 'Cocina');
    final arroces = await h.repo.createChapter(book.id, title: 'Arroces');
    final paellas =
        await h.repo.createChapter(book.id, title: 'Paellas', parentChapterId: arroces.id);
    await h.restart();

    await h.openAppBarMenu();
    await h.tapText('Importar receta');
    final android = $.platform.android;
    try {
      await android.waitUntilVisible(AndroidSelector(text: 'Paella.receta'),
          timeout: const Duration(seconds: 5));
    } catch (_) {
      await android.tap(AndroidSelector(contentDescription: 'Show roots'));
      await android.tap(AndroidSelector(text: 'Downloads'));
    }
    await android.tap(AndroidSelector(text: 'Paella.receta'));
    await h.waitFor(find.text('Capítulo original: Arroces › Paellas'));
    await h.tap(find.widgetWithText(FilledButton, 'Importar'));
    await h.waitFor(find.text('Receta importada en Cocina › Arroces › Paellas'));
    expect((await h.repo.listRecipes(paellas.id)).map((r) => r.title), ['Paella']);
  });
}

/// Taps what starts an export, without waiting for animations to settle:
/// the system dialog stops the app, so no frames would come to settle them.
Future<void> _startExport(AppHarness h, Finder finder) async {
  await h.reveal(finder);
  await h.tester.tap(finder.first);
  await h.tester.pump();
}

/// The save button of the system save dialog (DocumentsUI).
final _saveButton = AndroidSelector(resourceName: 'android:id/button1');

/// Accepts the system save dialog as it opens (in Documents, suggested name).
Future<void> _acceptSaveDialog(PatrolIntegrationTester $) =>
    $.platform.android.tap(_saveButton, timeout: const Duration(seconds: 15));

/// The place named in the confirmation message that starts with [prefix].
Future<String> _shownLabel(AppHarness h, String prefix) async {
  await h.waitFor(find.textContaining(prefix), timeout: const Duration(seconds: 60));
  final shown = (find.textContaining(prefix).evaluate().first.widget as Text).data!;
  return shown.substring(prefix.length);
}

