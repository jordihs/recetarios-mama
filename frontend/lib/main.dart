import 'package:appflowy_editor/appflowy_editor.dart'
    show AppFlowyEditorL10n, AppFlowyEditorLocalizations;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'package:recetarios/app/app.dart';
import 'package:recetarios/app/boot_screens.dart';
import 'package:recetarios/app/providers.dart';
import 'package:recetarios/data/local/app_database.dart';

Future<void> main() async {
  await bootstrap();
}

/// Opens the database and runs the app. [dataDir] and [overrides] exist for
/// integration tests, which run the real app against a throwaway data folder
/// and fake platform services; the app itself always calls this with neither.
/// Returns the opened database (null if opening failed) so tests can close it
/// before restarting.
Future<AppDatabase?> bootstrap({String? dataDir, List<Override> overrides = const []}) async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BootSplash());
  AppFlowyEditorL10n.current =
      await AppFlowyEditorLocalizations.load(const Locale('es', 'VE'));
  try {
    final db = await AppDatabase.open(dataDir: dataDir);
    runApp(
      ProviderScope(
        // Fresh container on every bootstrap (tests restart the app with
        // runApp; reusing the old scope would swap the database under it).
        key: UniqueKey(),
        overrides: [appDatabaseProvider.overrideWithValue(db), ...overrides],
        child: RecetariosApp(),
      ),
    );
    return db;
  } catch (e) {
    runApp(BootFailure(error: '$e'));
    return null;
  }
}
