import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'package:recetarios/data/local/app_database.dart';
import 'package:recetarios/data/local/image_store.dart';
import 'package:recetarios/data/local/library_json.dart';
import 'package:recetarios/data/local/local_repository.dart';

class ArchiveException implements Exception {
  ArchiveException(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => message;
}

/// Adds the image files for [hashes] to a ZIP being written, under
/// `images/<hash>.<ext>`; images missing from the store are skipped.
Future<void> addImagesToZip(
    ZipFileEncoder encoder, ImageStore imageStore, Iterable<String> hashes) async {
  for (final hash in hashes) {
    final path = imageStore.pathFor(hash);
    if (path == null) continue;
    final file = File(path);
    if (!await file.exists()) continue;
    final bytes = await file.readAsBytes();
    final ext = p.extension(path).replaceFirst('.', '');
    encoder.addArchiveFile(ArchiveFile('images/$hash.$ext', bytes.length, bytes));
  }
}

/// Adds every image under `images/` in [archive] to the image store.
/// Entries are read one at a time and released after use, so a large archive
/// read from a file never sits in memory whole.
Future<void> ingestZipImages(Archive archive, ImageStore imageStore) async {
  for (final file in archive.files) {
    if (file.isFile && file.name.startsWith('images/')) {
      final bytes = file.readBytes();
      if (bytes != null) await imageStore.ingest(bytes);
      file.clear();
    }
  }
}

class ArchiveService {
  ArchiveService(AppDatabase appDb, ImageStore imageStore, LocalRepository repo)
      : _db = appDb.db,
        _imageStore = imageStore,
        _repo = repo;

  final Database _db;
  final ImageStore _imageStore;
  final LocalRepository _repo;

  Future<void> export(String targetPath) async {
    final books = [
      for (final row in await _db.query('books', orderBy: 'position ASC'))
        await exportBook(_db, row),
    ];
    final manifest = jsonEncode({'format_version': 2, 'books': books});
    final manifestBytes = Uint8List.fromList(utf8.encode(manifest));

    final encoder = ZipFileEncoder();
    encoder.create(targetPath);
    encoder.addArchiveFile(ArchiveFile('library.json', manifestBytes.length, manifestBytes));
    await addImagesToZip(encoder, _imageStore, {for (final b in books) ...bookImageHashes(b)});
    encoder.closeSync();
  }

  /// Replaces the whole library with the `.recetarios` archive at [path].
  /// The archive is read from the file entry by entry (libraries can be
  /// 150 MB), never loaded whole.
  Future<void> importReplace(String path) async {
    final input = InputFileStream(path);
    try {
      final Archive archive;
      try {
        archive = ZipDecoder().decodeStream(input);
      } catch (_) {
        throw ArchiveException('archive_invalid', 'Archivo dañado');
      }
      await _importArchive(archive);
    } finally {
      await input.close();
    }
  }

  Future<void> _importArchive(Archive archive) async {
    final manifestFile = archive.findFile('library.json');
    if (manifestFile == null) {
      throw ArchiveException('archive_invalid', 'Archivo sin library.json');
    }
    final manifest = jsonDecode(utf8.decode(manifestFile.content as List<int>))
        as Map<String, dynamic>;
    manifestFile.clear();
    final version = manifest['format_version'] as int? ?? 0;
    if (version != 2) {
      throw ArchiveException(
        'archive_unsupported_version',
        'Versión de archivo no compatible: $version',
      );
    }

    await ingestZipImages(archive, _imageStore);

    await _db.transaction((txn) async {
      await txn.delete('books');
      final books = manifest['books'] as List? ?? [];
      for (int i = 0; i < books.length; i++) {
        final book = (books[i] as Map).cast<String, dynamic>();
        await insertBook(txn, book, position: book['position'] as int? ?? i);
      }
    });

    await _repo.rebuildFts();
  }
}
