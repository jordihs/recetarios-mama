// LOCAL PATCH (see VENDORED.md): upstream delegates to the file_picker plugin.
// The app replaces the editor's image block and picks images itself, so this
// picker is never reached; it reports "nothing picked".

import 'package:appflowy_editor/src/editor/util/file_picker/file_picker_service.dart';

class FilePicker implements FilePickerService {
  @override
  Future<String?> getDirectoryPath({String? title}) async => null;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus p1)? onFileLoading,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
  }) async =>
      null;

  @override
  Future<String?> saveFile({
    String? dialogTitle,
    String? fileName,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    bool lockParentWindow = false,
  }) async =>
      null;
}
