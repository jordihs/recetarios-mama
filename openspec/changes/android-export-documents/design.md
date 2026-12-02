# Design

## Context

See proposal.md (Why) for the motivation. The current state, as observed:

- **The save-location call:** `PlatformServices.libraryExportPath(suggestedName, types)` returns a path.
  - On desktop it comes from `file_selector`'s `getSaveLocation`.
  - On Android it is `getExternalStorageDirectory()/<name>`, because `file_selector` has no save dialog on Android.
- **The three export flows** (library, book, recipe) take that path, write the archive there (`ArchiveService.export`, `ItemFileService.exportBook` / `exportRecipe`), and show it in "… exportado(a) en {path}".
- **Android native code:** `MainActivity.kt` is a bare `FlutterActivity`. The app has no method channels.
- **Android versions:** `minSdk` is 24 (Flutter default), and `targetSdk` is Flutter's latest. Under scoped storage the app cannot write `/sdcard/Documents` with `File`, but the Storage Access Framework (SAF) can create a document there without any permission.
- **Tests:**
  - Windows journeys and widget tests fake `libraryExportPath` (`exportPathQueue`, `suggestedNames`).
  - Two Patrol tests read the external-files path from the snackbar and check the file with `File.existsSync`.

## Goals / Non-Goals

**Goals:**
- One save-dialog flow on every platform for the three exports.
- On Android, the dialog opens in Documents, and the message shows a human-readable location.
- Android exports never land in the app's private folders. Without a dialog, they go straight to Documents.
- No new Dart or Gradle dependency. The only Android permission is the legacy storage permission, on Android 7–9 and only for the no-dialog fallback.

**Non-Goals:**
- **PDF output** on Android.
- **Importing:** it already uses the document picker.
- **Remembering the last folder chosen.** The system dialog itself often reopens there.
- **Overwriting existing files.** The owner chose numbered names, which the system provides.

## Decisions

1. **The Android save dialog is SAF `ACTION_CREATE_DOCUMENT`, through a small method channel in `MainActivity`.**
   - **The channel:** `recetarios/export`, with three methods:
     - **`createDocument(name)`:** starts the intent with:
       - `CATEGORY_OPENABLE`;
       - MIME `application/octet-stream`;
       - `EXTRA_TITLE = name`;
       - on API 26 and later, `EXTRA_INITIAL_URI` = `DocumentsContract.buildDocumentUri("com.android.externalstorage.documents", "primary:Documents")`.

       It returns the document URI, or null if the user cancelled. It uses `onActivityResult` with a pending result; only one export runs at a time.
     - **`writeDocument(uri, sourcePath)`:** copies the file into `contentResolver.openOutputStream(uri, "wt")`, then returns the location label. The label is the display name (`OpenableColumns.DISPLAY_NAME`) prefixed by the folder taken from the document id (`primary:Documents/x` gives `Documents/x`). If the id is not of that form, it is the display name alone.
     - **`deleteDocument(uri)`:** `DocumentsContract.deleteDocument`, used to clean up after a failed export.
     - **`saveToDocuments(name, sourcePath)`:** the no-dialog fallback (Decision 2). It returns the label, or throws `documents_unwritable`.
       - **API 29 and later:** a MediaStore insert into `MediaStore.Files.getContentUri("external")` with `DISPLAY_NAME = name`, `MIME_TYPE = application/octet-stream` and `RELATIVE_PATH = Documents/`. Then it copies the file and reads back the actual display name, because MediaStore numbers a clashing name itself.
       - **API 24–28:** it requests `WRITE_EXTERNAL_STORAGE` at runtime (declared with `maxSdkVersion="28"`). Once granted, it writes to `Environment.getExternalStoragePublicDirectory(DIRECTORY_DOCUMENTS)`, picking `name (n).ext` itself if the name is taken. Refusal or an I/O error throws `documents_unwritable`.
   - **Numbered names:** `application/octet-stream` makes the storage provider keep the `.recetarios`/`.libro`/`.receta` extension unchanged (a type like `application/zip` would add `.zip`). The provider numbers a clashing name itself (`name (1).ext`), which gives the owner's choice for free.
   - **Alternative:** a pub plugin (e.g. `file_saver`, `flutter_file_dialog`). Rejected: niche dependencies for about 60 lines of Kotlin.
   - **Alternative:** MediaStore writes straight into Documents with no dialog, every time. Rejected: the owner wants a dialog. It is used only as the fallback.

2. **`PlatformServices.libraryExportPath` becomes `saveExport(suggestedName, types, write)`.**
   - **Its shape:** `Future<String?> saveExport(String suggestedName, List<XTypeGroup> types, Future<void> Function(String path) write)`. It returns the location to show, or null if the user cancelled.
   - **Desktop:** `getSaveLocation`, then `write(path)`, then it returns `path`. That is today's behaviour.
   - **Android, in order:**
     1. `createDocument` (asked first, so cancelling costs nothing);
     2. `write` to a temp file named after the suggested name, under `getTemporaryDirectory()/export/`;
     3. `writeDocument`;
     4. it deletes the temp file and returns the label.

     If `write` or the copy fails, it deletes the created document, so no empty file stays behind, and rethrows. The flows show the error as today.
   - **Fallback, never the private folder (owner's rule):**
     - **When:** `createDocument` reports that no app handles the intent (`ActivityNotFoundException`).
     - **What it does:** writes the temp file, calls `saveToDocuments`, deletes the temp file and returns the label.
     - **If that fails:** it throws, and the flow shows "No se ha podido guardar en Documentos". Nothing is written anywhere else.
   - **Callers:** the three flows pass their write as a closure and show the returned label in the existing message. The l10n strings keep their wording.
   - **Alternative:** keep returning a path and copy afterwards in each flow. Rejected: it would spread platform logic into three flows.

3. **Test seams.**
   - **The fakes:** `fake_platform_services.dart` and the harness implement `saveExport`. They pop `exportPathQueue` (null means cancelled), record `suggestedNames`, call `write(path)` and return the path. Existing journeys and widget tests then keep their assertions with only the method renamed.
   - **The Patrol tests** drive the real system dialog. They wait for and tap its save button ("SAVE"/"Guardar" depending on the emulator locale), then read the snackbar.
   - **The file check:** the app cannot read `/sdcard/Documents` with `File` under scoped storage. Existence is checked through the label, and for the numbered-name scenario through two exports giving different labels.
   - **Leftover files:** Documents keeps files between local runs. The tests therefore accept `name.ext` or `name (n).ext` for the first export, and for "Name already taken" require the second label to differ and match `name (n).ext`.

## Risks / Trade-offs

- **Some vendors' documents UIs ignore `EXTRA_INITIAL_URI`,** and on API 24–25 it does not exist. The dialog then opens elsewhere, usually in Recent or the last folder used.
  - **Mitigation:** acceptable, because the user can still navigate. The owner check uses a real phone.
- **A provider may still change the extension.**
  - **Mitigation:** the Patrol tests assert the exact extension in the label.
- **The no-dialog fallback cannot be reached on a normal emulator or phone.** Every stock Android has the documents UI.
  - **Mitigation:** unit tests cover the Dart side through a mocked channel.
  - **The real Kotlin fallback:** a Dart-side test hook on the Android saver (`@visibleForTesting` flag, "act as if no dialog") makes it skip `createDocument`, so a Patrol test exercises `saveToDocuments` for real:
    - **MediaStore path:** on the API 34 emulator, in CI too;
    - **Permission path:** on the local `Pixel_6_API_28` emulator (Android 9), tapping "Allow" in the permission prompt. This one runs locally only, because CI runs API 34.
- **SAF access is only for the one document.** The temporary copy doubles the disk use during a library export (about 12 MB today).
  - **Mitigation:** the temp file is deleted right after the copy, success or failure.
- **The pending-result state in `MainActivity` is lost if the activity is recreated** while the dialog is open (e.g. on rotation).
  - **Mitigation:** the call then completes as cancelled, and the user retries. Rare, and the same as other system pickers.

## Migration Plan

- **Nothing to migrate.** Old exports stay in the external files folder, and no setting refers to it.
- **Rollback:** revert the commit.
