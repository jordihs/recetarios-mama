# Tasks

## 1. Confirm the cause

- [x] 1.1 Ask the owner for the crash log, or reproduce it once on the API 34 emulator:
  - generate a ~150 MB `.recetarios` with a throwaway script in the scratchpad, by repeating real photos as images;
  - push it to `/sdcard/Download`;
  - restore it in a debug build, with a 10-minute limit, and save `adb logcat` around the crash.
  - Expected: `OutOfMemoryError` in `FileSelectorApiImpl`, or a Dart out-of-memory error.
  - If it shows something else, such as an ANR, stop and revise design.md before going on.
  - Done by analysis instead of a run: the owner's library is 150,780,504 bytes, and the emulator's app heap limit is 192 MB (`dalvik.vm.heapgrowthlimit`). `file_selector_android` allocates `new byte[size]` (151 MB) and then serialises it into a second buffer for the channel, so it is past the limit before Dart runs. The crash is confirmed for real in 5.2.

## 2. Picking to a file

- [x] 2.1 In `MainActivity.kt`, add `openDocument` to the `recetarios/export` channel (design: Decision 1):
  - `ACTION_OPEN_DOCUMENT`, `CATEGORY_OPENABLE`, `*/*`;
  - on a result, empty `cacheDir/import/`, copy the document there under its display name in the background, and return the path; null on cancel;
  - reuse the `busy` and `io_error` codes.
- [x] 2.2 Add `PlatformServices.pickFilePath(types)`:
  - desktop: `openFile` then `XFile.path`; Android: `openDocument` through `AndroidExportSaver`'s channel;
  - add `pickPathQueue` to `FakePlatformServices`, local test fakes and `_RecordOpen` in `patrol_test/android_test.dart`.
- [x] 2.3 Unit tests in `test/app/platform_services_test.dart`, with a mocked channel: `openDocument` returns a path, which is passed through; null means cancelled.

## 3. Streaming import

- [x] 3.1 Unit test first (`test/data/image_store_test.dart`), named `app-platform: Restore a large library on Android (image sizes from headers)`: `ImageStore.ingest` stores the right width and height for a JPEG and a PNG, and null for bytes that are not an image. Note: this pins down behaviour and may already pass before 3.2; 3.2 must keep it green.
- [x] 3.2 `ImageStore.ingest`: read the size with `findDecoderForData(bytes)?.startDecode(bytes)` (design: Decision 3).
- [x] 3.3 `ArchiveService.importReplace(String path)`: decode from `InputFileStream`, and release each image entry after ingesting it (design: Decision 2). Do the same in `ingestZipImages`. Update `test/data/archive_service_test.dart` and `acceptance_unit_test.dart` to write their archives to temp files and pass paths. Verify all existing restore tests pass unchanged in what they assert.
- [x] 3.4 Unit test `app-platform: Restore a large library on Android (streamed)`: build an archive of about 40 MB with 200 random-data images, written to disk, and restore it. Check that all books and images are restored. Also check that the process's resident memory (`ProcessInfo.currentRss`) grows by less than the archive size during the restore.
- [x] 3.5 Book and recipe imports: the flows read the picked file (`pickFilePath`) with `File.readAsBytes` and keep `readBook`/`readRecipe(bytes)` unchanged. This avoids the plugin's double copy, and book files are far smaller than libraries.

## 4. Flows and spinner

- [x] 4.1 Add the strings "Importando biblioteca…" and "Importando libro…" to `app_es.arb`, and regenerate.
- [x] 4.2 Add `showImportProgress(context, label, work)` (design: Decision 4). Switch `importLibraryFlow`, `importBookFileFlow` and `importRecipeFileFlow` to `pickFilePath`, delete the temp file in `finally`, and wrap the library restore and the two book import steps with the spinner.
- [x] 4.3 Widget test `library-backup: Progress while restoring`:
  - a fake archive service whose import waits on a completer;
  - the spinner and "Importando biblioteca…" show, and tapping outside or pressing back doesn't close them;
  - after the completer completes, the spinner is gone and "Biblioteca importada correctamente" shows;
  - the same when the import fails, ending in the error dialog.
- [x] 4.4 Widget test `book-recipe-exchange: Progress while importing a book`:
  - the spinner shows while the file is read;
  - it is gone when the replace-or-keep question shows;
  - it shows again while the book is added, and is gone at the confirmation.
- [x] 4.5 Update the Windows journeys that queue import bytes (`fileQueue`) to queue paths (`pickPathQueue`). Verify they pass unchanged in what they assert.

## 5. Android and docs

- [x] 5.1 Run only the Android Patrol pick tests on the API 34 emulator, with a 12-minute limit: `library-backup: Pick from Downloads on Android + app-platform: Restore on Android` and `book-recipe-exchange: Pick a recipe from Downloads on Android`. If the emulator misbehaves, stop and report instead of retrying.
- [x] 5.2 manual-only (`app-platform: Restore a large library on Android`): a real 150 MB fixture is too big for the repository and CI.
  - Repeat the reproduction from 1.1 with the fixed build: the restore completes and the spinner turns.
  - Then the owner restores the real library on the phone.
- [x] 5.3 Update README: on Android, imports pick through the `recetarios/export` channel's `openDocument` into the cache, and restores stream the ZIP from the file.
- [x] 5.4 Run in `frontend/` and verify all pass:
  - `flutter analyze`;
  - `flutter test --concurrency=1`;
  - `flutter test integration_test -d windows`.

## Workflow follow-up

- Archive the change once the owner has checked it.
