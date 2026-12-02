// Android suite (run on an emulator or device with Patrol):
//   adb push ../database/biblioteca.recetarios /sdcard/Download/
//   adb push patrol_test/Paella.receta /sdcard/Download/
//   patrol test -t patrol_test/android_test.dart
// Covers what only fails on Android: the system document picker (content
// URIs), a full library restore with SQLite on Android, search and PDF
// generation on the device, and where Android exports land.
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
  Future<String?> libraryExportPath(String name, List<XTypeGroup> types) =>
      _real.libraryExportPath(name, types);
  @override
  Future<String?> pickDirectory() => _real.pickDirectory();
  @override
  Future<void> openInOs(String path) async => opened.add(path);
}

void main() {
  patrolTest(
      'library-backup: Pick from Downloads on Android + app-platform: Restore on Android',
      ($) async {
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
    await h.tapTooltip('Imprimir');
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
    await h.tapText('Exportar biblioteca');
    await h.waitFor(find.textContaining('Biblioteca exportada en'));
    final shown = (find.textContaining('Biblioteca exportada en').evaluate().first.widget as Text).data!;
    final path = shown.substring(shown.indexOf('/'));
    expect(path, contains('/Android/data/net.posteo.jordihernandez.recetarios/files/'));
    expect(path, endsWith('biblioteca.recetarios'));
    expect(File(path).existsSync(), isTrue);
  });

  patrolTest('book-recipe-exchange: Export a book on Android', ($) async {
    final h = await AppHarness.start($.tester, realPlatform: true);
    final book = await h.repo.createBook(title: 'Cocina');
    await h.repo.createChapter(book.id, title: 'Arroces');
    await h.restart();

    await h.openCardMenu('Cocina');
    await h.tapText('Exportar libro (.libro)');
    await h.waitFor(find.textContaining('Libro exportado en'));
    final shown = (find.textContaining('Libro exportado en').evaluate().first.widget as Text).data!;
    final path = shown.substring(shown.indexOf('/'));
    expect(path, contains('/Android/data/net.posteo.jordihernandez.recetarios/files/'));
    expect(path, endsWith('Cocina.libro'));
    expect(File(path).existsSync(), isTrue);
  });

  patrolTest('book-recipe-exchange: Pick a recipe from Downloads on Android', ($) async {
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
