import 'dart:io';

import 'package:recetarios/data/local/app_database.dart';
import 'package:recetarios/data/local/archive_service.dart';
import 'package:recetarios/data/local/image_store.dart';
import 'package:recetarios/data/local/legacy_importer.dart';
import 'package:recetarios/data/local/local_repository.dart';

/// Bundles all data-layer objects for a single test.
/// Each instance owns an isolated temp directory and an in-memory SQLite
/// database; call [dispose] in tearDown to release both.
class TestDatabaseFixture {
  TestDatabaseFixture._(this.db, this.imageStore, this.repo, this.archive,
      this.legacyImporter, this._dir);

  final AppDatabase db;
  final ImageStore imageStore;
  final LocalRepository repo;
  final ArchiveService archive;
  final LegacyImporter legacyImporter;
  final Directory _dir;

  Future<void> dispose() async {
    await db.close();
    try {
      await _dir.delete(recursive: true);
    } catch (_) {}
  }
}

Future<TestDatabaseFixture> openTestDatabase() async {
  final dir = await Directory.systemTemp.createTemp('recetarios_test_');
  final db = await AppDatabase.openInMemory(dataDir: dir.path);
  final imageStore = ImageStore(db);
  final repo = LocalRepository(db);
  final archiveSvc = ArchiveService(db, imageStore, repo);
  final legacy = LegacyImporter(repo, imageStore);
  return TestDatabaseFixture._(db, imageStore, repo, archiveSvc, legacy, dir);
}

/// Returns a no-op [ImageStore] for widget tests (no database, no disk I/O).
Future<ImageStore> testImageStore() async => ImageStore.forTest();
