# Proposal

## Why

Restoring a very large library (a ~150 MB `.recetarios`) closes the app on Android. The file picker plugin (`file_selector_android` 0.5.2) loads the whole picked file into one Java byte array. It then sends a second copy over the plugin channel into Dart. The import then unpacks the ZIP in memory and fully decodes every image to read its size. For a library this big, that runs out of memory.

The restore also gives no feedback: nothing on screen moves until it ends, so the app looks frozen.

## What Changes

- **Large files on Android:** imports stop holding the picked file in memory.
  - **Picking:** on Android the picked file is copied in pieces into a temporary file in the app cache, through the app's own channel in `MainActivity` (`ACTION_OPEN_DOCUMENT`). The import then reads that file. The temporary file is deleted afterwards. On desktop the picked file's own path is used.
  - **Which imports:** "Importar biblioteca", "Importar libro" and "Importar receta", since all three share the same picker problem. Image pickers (covers, editor images) are not changed: images are small.
- **Restoring from a file:** the library restore reads the ZIP from the file one entry at a time instead of loading it all. Image sizes are read from the file header, not by decoding the whole image.
- **Progress while importing:** while a library or book import runs, a dialog that can't be dismissed shows a spinner and "Importando biblioteca…" or "Importando libro…". It closes when the import ends, whether it succeeded or failed. Recipe imports are small and already go through a dialog, so they get no spinner.
- **No change** to the archive formats, the confirmation dialogs or the results of an import.

## Capabilities

### New Capabilities

### Modified Capabilities
- `app-platform`: "Large operations work on Android". It adds a size the restore must handle (a library of about 150 MB with many images) and a scenario for it.
- `library-backup`: "Restore replaces the whole library". It adds the progress indicator while restoring.
- `book-recipe-exchange`: a new requirement, "Progress while importing a book", for the spinner while a book is imported.

## Impact

- **Android native:**
  - `MainActivity.kt`: a new `openDocument` method on the existing `recetarios/export` channel, which copies the picked document to the app cache and returns the path.
  - This builds on the android-export-documents change, which adds that channel. That change must be committed first.
- **Dart:**
  - `lib/app/platform_services.dart`: a new `pickFilePath(types)`.
  - `lib/data/local/archive_service.dart`: `importReplace(String path)` reads the ZIP from the file.
  - `lib/data/local/image_store.dart`: reads image sizes from the header.
  - `lib/data/local/item_file_service.dart`: reads `.libro` and `.receta` from a path.
  - `lib/features/transfer/library_transfer_flow.dart` and `item_transfer_flow.dart`: use the new picker and show the progress dialog.
  - New Spanish strings.
- **Tests:**
  - fakes and the integration harness (`pickFilePath`);
  - archive and item-file unit tests (now given paths);
  - new widget tests for the progress dialog;
  - the Android Patrol pick tests.
- **Dependencies:** none new. The `archive` and `image` packages already support reading from a file and reading image headers.
