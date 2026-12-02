# Tasks

## 1. Android save dialog (native)

- [x] 1.1 In `frontend/android/app/src/main/kotlin/.../MainActivity.kt`, add the `recetarios/export` method channel (design: Decision 1):
  - `createDocument(name)`: `ACTION_CREATE_DOCUMENT`, `CATEGORY_OPENABLE`, `application/octet-stream`, `EXTRA_TITLE`, and `EXTRA_INITIAL_URI` = Documents on API 26 and later. It returns the URI, or null on cancel. It reports `ActivityNotFoundException` as a distinct error code.
  - `writeDocument(uri, sourcePath)`: copies with `openOutputStream(uri, "wt")` and returns the label ("Documents/<display name>", or the display name alone).
  - `deleteDocument(uri)`;
  - `saveToDocuments(name, sourcePath)`:
    - **API 29 and later:** MediaStore into `Documents/`, reading back the numbered display name;
    - **API 24–28:** request `WRITE_EXTERNAL_STORAGE`, then write to the public Documents folder with self-numbered names;
    - on refusal or error it throws `documents_unwritable`.
  - Declare `WRITE_EXTERNAL_STORAGE` with `android:maxSdkVersion="28"` in `AndroidManifest.xml`.

## 2. Platform service

- [x] 2.1 Write unit tests in `frontend/test/app/platform_services_test.dart` for the Android save logic, with a mocked `recetarios/export` channel and a temp dir. Verify each fails before 2.2:
  - `library-backup: Cancel an export on Android`: createDocument returns null, so `write` is never called and nothing is returned;
  - a successful save writes to a temp file, copies it, deletes it and returns the label;
  - a failing `write` deletes the created document and rethrows;
  - `library-backup: No save dialog on Android`, Dart side: when there is no documents UI, it writes a temp file, calls `saveToDocuments` and returns its label. When `saveToDocuments` fails, it throws, and no other location is used.
- [x] 2.2 Replace `PlatformServices.libraryExportPath` with `saveExport(suggestedName, types, write)` (design: Decision 2):
  - desktop keeps `getSaveLocation`;
  - the Android logic sits in a testable class that takes the channel and the directories.
  - Update `test/helpers/fake_platform_services.dart`, any local fakes in widget tests, and the integration harness, so they pop `exportPathQueue`, record `suggestedNames`, call `write` and return the path.
  - Verify the 2.1 tests pass.
- [x] 2.3 Add the Spanish string "No se ha podido guardar en Documentos" to `frontend/l10n/app_es.arb`, regenerate, and show it when `saveExport` fails with `documents_unwritable`.
- [x] 2.4 Switch the three export flows (`library_transfer_flow.dart`, and the book and recipe exports in `item_transfer_flow.dart`) to `saveExport`, showing the returned label in the existing messages. Verify that all widget tests and these existing Windows journeys pass unchanged in what they assert:
  - `library-backup: Export on desktop`;
  - `book-recipe-exchange: Export a book on desktop`;
  - `book-recipe-exchange: Export from the book page` (widget);
  - `book-recipe-exchange: Export a recipe`.

## 3. Android tests

- [x] 3.1 Update and add the Android/Patrol tests in `frontend/patrol_test/android_test.dart`, driving the system save dialog (tap its save button, "SAVE" or "Guardar"):
  - `library-backup: Export on Android` (label `Documents/biblioteca.recetarios`, or a numbered variant if one is left from an earlier run);
  - `library-backup: Cancel an export on Android` (press back in the dialog; no confirmation message);
  - `book-recipe-exchange: Export a book on Android` (label `Documents/Cocina….libro`);
  - `book-recipe-exchange: Export a recipe on Android` (label `Documents/Paella….receta`);
  - `book-recipe-exchange: Name already taken on Android` (export the same book twice; the second label differs and matches `Cocina (n).libro`);
  - `library-backup: No save dialog on Android`. The saver's test hook skips the dialog, and the label is `Documents/biblioteca….recetarios`. On API 28 the test also taps "Allow" in the permission prompt.

  Verify:
  - they pass on the API 34 emulator;
  - the files appear in the Files app (`adb shell ls /sdcard/Documents`);
  - `library-backup: No save dialog on Android` also passes on the local `Pixel_6_API_28` emulator (Android 9, permission path).

## 4. Docs and verification

- [x] 4.1 Update the README architecture note: on Android, exports go through the system save dialog (SAF), opening in Documents, through the `recetarios/export` channel in `MainActivity`.
- [x] 4.2 Run in `frontend/` (with `PATROL_ANALYTICS_ENABLED=false`), and verify all pass:
  - `flutter analyze`;
  - `flutter test --concurrency=1`;
  - `flutter test integration_test -d windows`.
- [ ] 4.3 Owner check on an Android phone with the release APK:
  - export the library, a book and a recipe;
  - check that the dialog opens in Documents;
  - check that the files show in the Files app;
  - export one again and check the numbered name;
  - import one of them back.

## Workflow follow-up

- Archive the change once the owner has checked it.
