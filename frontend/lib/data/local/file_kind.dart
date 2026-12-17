import 'package:archive/archive_io.dart';

/// What an app file holds, as told by its manifest entry
/// (openspec/specs/app-platform: "Opening a file runs its import").
enum FileKind { library, book, recipe, unknown }

/// The kind of the file at [path], from its content, not its name: files
/// handed over by other Android apps often have no extension. Only the ZIP's
/// directory is read, so a 150 MB library costs next to nothing. Anything
/// that isn't a readable app ZIP is [FileKind.unknown].
Future<FileKind> detectFileKind(String path) async {
  InputFileStream? input;
  try {
    input = InputFileStream(path);
    final archive = ZipDecoder().decodeStream(input);
    if (archive.findFile('library.json') != null) return FileKind.library;
    if (archive.findFile('libro.json') != null) return FileKind.book;
    if (archive.findFile('receta.json') != null) return FileKind.recipe;
    return FileKind.unknown;
  } catch (_) {
    return FileKind.unknown;
  } finally {
    await input?.close();
  }
}
