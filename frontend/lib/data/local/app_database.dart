import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite3_lib;

class AppDatabase {
  AppDatabase._(this.db, this.dataDir);

  final Database db;
  final String dataDir;

  static const _version = 3;

  /// [dataDir] overrides the platform data folder; only integration tests
  /// pass it, so they never touch the user's real library.
  static Future<AppDatabase> open({String? dataDir}) async {
    final dir = dataDir ?? await _resolveDataDir();
    await Directory(dir).create(recursive: true);
    await Directory(p.join(dir, 'images')).create(recursive: true);

    if (!kIsWeb && !Platform.isIOS) {
      // Use sqlite3_flutter_libs' custom SQLite (FTS5-enabled) on all native
      // platforms.  Android's OS-bundled SQLite may lack FTS5 on older devices.
      if (Platform.isAndroid) {
        // sqlite3 on Android needs an explicit, writable temp directory for
        // anything that spills to a temp b-tree (large transactions, FTS5
        // index (re)builds, ORDER BY on big result sets). Without this it
        // fails with SQLITE_IOERR_GETTEMPPATH — which is what breaks the
        // library import, since it runs inside one big transaction and
        // rebuilds the FTS index. See sqlite3_flutter_libs README ("Providing
        // a temporary path").
        final tempDir = await getTemporaryDirectory();
        sqlite3_lib.sqlite3.tempDirectory = tempDir.path;
      }
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dbPath = p.join(dir, 'recetarios.db');
    final database = await openDatabase(
      dbPath,
      version: _version,
      onCreate: _createSchema,
      onUpgrade: _upgradeSchema,
      onOpen: (db) => db.execute('PRAGMA foreign_keys = ON'),
    );
    return AppDatabase._(database, dir);
  }

  static Future<String> _resolveDataDir() async {
    final fromEnv = kIsWeb
        ? null
        : dataDirFromEnvironment(
            isWindows: Platform.isWindows,
            isLinux: Platform.isLinux,
            environment: Platform.environment,
          );
    if (fromEnv != null) return fromEnv;
    final dir = await getApplicationDocumentsDirectory();
    return p.join(dir.path, 'recetarios-mama');
  }

  /// The data folder for Windows and Linux, from environment variables, or
  /// null when the platform-specific documents folder should be used
  /// (Android, or no usable variable). Pure so it can be unit tested.
  @visibleForTesting
  static String? dataDirFromEnvironment({
    required bool isWindows,
    required bool isLinux,
    required Map<String, String> environment,
  }) {
    String? nonEmpty(String key) {
      final v = environment[key];
      return (v == null || v.isEmpty) ? null : v;
    }

    if (isWindows) {
      final local = nonEmpty('LOCALAPPDATA');
      if (local != null) return p.join(local, 'recetarios-mama');
    }
    if (isLinux) {
      final xdg = nonEmpty('XDG_DATA_HOME');
      if (xdg != null) return p.join(xdg, 'recetarios-mama');
      final home = nonEmpty('HOME');
      if (home != null) return p.join(home, '.local', 'share', 'recetarios-mama');
    }
    return null;
  }

  static Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS books (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        cover_image TEXT,
        presentation TEXT NOT NULL DEFAULT '',
        note TEXT,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS chapters (
        id TEXT PRIMARY KEY,
        book_id TEXT NOT NULL REFERENCES books(id) ON DELETE CASCADE,
        parent_chapter_id TEXT REFERENCES chapters(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        cover_image TEXT,
        presentation TEXT NOT NULL DEFAULT '',
        note TEXT,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS recipes (
        id TEXT PRIMARY KEY,
        chapter_id TEXT NOT NULL REFERENCES chapters(id) ON DELETE CASCADE,
        title TEXT NOT NULL,
        image TEXT,
        introduction TEXT NOT NULL DEFAULT '',
        ingredients TEXT NOT NULL DEFAULT '{"servings":null,"groups":[]}',
        preparation TEXT NOT NULL DEFAULT '',
        note TEXT,
        position INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS images (
        hash TEXT PRIMARY KEY,
        ext TEXT NOT NULL,
        width INTEGER,
        height INTEGER,
        created_at TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
    // Standalone FTS5 (no content= clause) so cascade-deletes on recipes
    // do not corrupt the index.  The trigger below keeps them in sync.
    await db.execute('''
      CREATE VIRTUAL TABLE IF NOT EXISTS recipe_fts
        USING fts5(title, introduction, preparation, note)
    ''');
    await db.execute('''
      CREATE TRIGGER IF NOT EXISTS recipes_fts_after_delete
      AFTER DELETE ON recipes BEGIN
        DELETE FROM recipe_fts WHERE rowid = OLD.rowid;
      END
    ''');
    await _createFavoritesTables(db);
  }

  static Future<void> _createFavoritesTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS favorite_recipes (
        recipe_id TEXT PRIMARY KEY REFERENCES recipes(id) ON DELETE CASCADE,
        position INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS favorite_chapters (
        chapter_id TEXT PRIMARY KEY REFERENCES chapters(id) ON DELETE CASCADE,
        position INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');
  }

  static Future<void> _upgradeSchema(
      Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // v1 used content=recipes FTS5 which corrupts when cascade-deletes bypass
      // the manual FTS cleanup.  Replace with a standalone FTS5 table + trigger.
      await db.execute('DROP TABLE IF EXISTS recipe_fts');
      await db.execute(
        'CREATE VIRTUAL TABLE recipe_fts USING fts5(title, introduction, preparation, note)',
      );
      await db.execute(
        'INSERT INTO recipe_fts(rowid, title, introduction, preparation, note) '
        'SELECT rowid, title, introduction, preparation, note FROM recipes',
      );
      await db.execute('''
        CREATE TRIGGER IF NOT EXISTS recipes_fts_after_delete
        AFTER DELETE ON recipes BEGIN
          DELETE FROM recipe_fts WHERE rowid = OLD.rowid;
        END
      ''');
    }
    if (oldVersion < 3) {
      await _createFavoritesTables(db);
    }
  }

  /// Creates an isolated in-memory database for unit tests.
  /// [dataDir] defaults to a system temp path; pass a unique temp directory
  /// when tests need to write image files (e.g. ArchiveService tests).
  static Future<AppDatabase> openInMemory({String? dataDir}) async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = dataDir ?? Directory.systemTemp.path;
    await Directory(p.join(dir, 'images')).create(recursive: true);
    final database = await openDatabase(
      inMemoryDatabasePath,
      // A separate database per call, so a test can hold two libraries.
      singleInstance: false,
      version: _version,
      onCreate: _createSchema,
      onOpen: (db) => db.execute('PRAGMA foreign_keys = ON'),
    );
    return AppDatabase._(database, dir);
  }

  Future<void> close() => db.close();
}
