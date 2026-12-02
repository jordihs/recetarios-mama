# Design

## Context

- **Picking:** all three imports pick their file with `PlatformServices.pickFileBytes` (`openFile` from `file_selector`, then `readAsBytes`).
  - On Android, `file_selector_android` 0.5.2 allocates `new byte[size]` for the whole document, reads it in full, and sends it over its Pigeon channel. That is a second, Dart-side copy. It also copies the document into its cache.
  - A 150 MB library therefore needs about 300 MB of heap before the import even starts.
- **Restoring:** `ArchiveService.importReplace(Uint8List)` calls `ZipDecoder().decodeBytes`.
  - `ingestZipImages` copies each entry (`Uint8List.fromList(file.content)`).
  - `ImageStore.ingest` fully decodes each image (`img.decodeImage`) only to store its width and height. A 12-megapixel photo decodes to about 48 MB of pixels, on the UI isolate.
- **Book and recipe files:** `ItemFileService.readBook` and `readRecipe` take bytes and decode the ZIP in memory too.
- **No feedback:** the flows show nothing between the confirmation and the final snackbar or dialog.
- **The channel:** `recetarios/export` in `MainActivity` (from android-export-documents) already does background copies with `inBackground`.
- **No crash log yet.** The memory sums above explain the crash. Task 1.1 records a logcat to confirm it before the fix.

## Goals / Non-Goals

**Goals:**
- A 150 MB library restores on Android without the app closing.
- Memory use during a restore grows with the largest single image, not with the archive.
- A spinner shows during library and book imports.

**Non-Goals:**
- Progress percentages or cancelling an import halfway.
- Image pickers (covers, editor images): images are small, and these keep `pickFileBytes`.
- Exports: they already stream to a file.
- Moving the restore to a background isolate. The awaited file and database writes between entries let frames render, so the spinner keeps turning. If it doesn't, a later change can move ZIP reading to an isolate.

## Decisions

### 1. Pick to a temporary file, not to bytes

`PlatformServices.pickFilePath(types)` returns the path of a readable local file, or null if the user cancelled.
- **Desktop:** `openFile(...)` and its `XFile.path`. `file_selector` on Windows and Linux doesn't read the bytes until asked.
- **Android:** a new `openDocument(mimeTypes)` method on the `recetarios/export` channel.
  - It starts `ACTION_OPEN_DOCUMENT` with `CATEGORY_OPENABLE` and type `*/*`. MIME types for `.recetarios`, `.libro` and `.receta` are not registered, so filtering by MIME would hide them. The plugin also accepts any file today.
  - On a result, it copies `openInputStream(uri)` into `cacheDir/import/<display name>` with a buffered `copyTo`, on a background thread (`inBackground`), and returns the path.
- **Cleanup:** the Dart side deletes the temp file after the import, in a `finally`. That cache folder is also emptied before each copy, so nothing piles up if the app was killed.
- **Alternative considered:** keep `file_selector` and use only `XFile.path`, the plugin's cache copy. Rejected: the plugin still allocates the full `byte[]` first, which is the crash.

### 2. Read the ZIP from the file, entry by entry

- `ArchiveService.importReplace(String path)` uses `ZipDecoder().decodeStream(InputFileStream(path))`. With archive 4, that reads the central directory and decompresses entries only on access.
- **Images:** each image entry is read with `readBytes()`, passed to `ImageStore.ingest`, then released with `entry.clear()`.
- **The manifest** (`library.json`) is read first, as today, and checks are unchanged.
- **Closing:** the input stream is closed in `finally`.
- `ingestZipImages` keeps its signature and does the same per-entry release. Book imports share it.
- `ItemFileService.readBook` and `readRecipe` keep taking bytes. The flows read the picked copy with `File.readAsBytes`. That avoids the plugin's Java array and channel copy, which is the crash, and book and recipe files are far smaller than a whole library. Streaming them too would mean keeping a file handle open across the replace-or-keep question, for little gain.

### 3. Image size from the header

`ImageStore.ingest` gets width and height with `findDecoderForData(bytes)?.startDecode(bytes)`, from the `image` package already in use. That reads only the header (JPEG SOF, PNG IHDR, …), not the pixels. If no decoder is found or the header can't be read, both stay null, as today when decoding fails.

### 4. The spinner

`showImportProgress(context, label, work)` (in `lib/features/transfer/`):
1. pushes a dialog with `barrierDismissible: false`, wrapped in `PopScope(canPop: false)`, that shows a `CircularProgressIndicator` and the label;
2. awaits `work`;
3. pops the dialog in `finally`;
4. returns or rethrows the result.

Where it's used:
- **Library restore:** it wraps `importReplace` from confirmation until it ends, with "Importando biblioteca…".
- **Book import:** "Importando libro…". It wraps `readBook` and `findBook` (the first spinner), then `importBook` after the replace-or-keep answer (a second spinner). The question is never shown under a spinner.
- **Recipe import:** no spinner (see the proposal).

### 5. Fakes and tests

- `FakePlatformServices` gets `pickPathQueue`. The integration journeys that queue import bytes today write them to a temp file first.
- The Android Patrol pick tests keep driving the real picker. Their selectors are unchanged, since `ACTION_OPEN_DOCUMENT` opens the same DocumentsUI.

## Risks / Trade-offs

- **Two copies on disk during an Android import** (the original and the cache copy). That's 150 MB of temporary space, which is acceptable, and the copy is deleted afterwards.
- **`*/*` lets the user pick any file:** this is the same as today. A wrong file is rejected by the existing archive checks.
- **The UI isolate still decompresses entries:** each one is short (one image). If the spinner stutters on a real phone, the follow-up is an isolate (see Non-Goals).
- **Crash cause not yet confirmed by a log:** task 1.1 captures it first. If the log shows something else, such as an ANR, the plan is revisited before going on.
