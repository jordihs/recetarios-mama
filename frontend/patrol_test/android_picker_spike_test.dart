// Spike (task 1.2): can Patrol drive Android's document picker to restore a
// library? Requires biblioteca.recetarios in /sdcard/Download (adb push).
import 'package:flutter/material.dart';
import 'package:patrol/patrol.dart';

import 'package:recetarios/main.dart' as app;

void main() {
  patrolTest('library-backup: Pick from Downloads on Android', ($) async {
    await app.main();
    await $.pumpAndSettle();

    await $(AppBar).$(Icons.more_vert).tap();
    await $('Importar biblioteca').tap();

    // Android document picker (system UI).
    await Future<void>.delayed(const Duration(seconds: 2));
    final android = $.platform.android;
    try {
      await android.waitUntilVisible(AndroidSelector(text: 'biblioteca.recetarios'),
          timeout: const Duration(seconds: 5));
    } catch (_) {
      // Picker opened elsewhere (e.g. Recent): go to Downloads via the drawer.
      await android.tap(AndroidSelector(contentDescription: 'Show roots'));
      await android.tap(AndroidSelector(text: 'Downloads'));
    }
    await android.tap(AndroidSelector(text: 'biblioteca.recetarios'));

    await $('Aceptar').tap();
    await $('Biblioteca importada correctamente')
        .waitUntilVisible(timeout: const Duration(seconds: 60));
  });
}
