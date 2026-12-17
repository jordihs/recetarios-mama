# Tasks

## 1. Dart: recognise and import an opened file

- [x] 1.1 Add `detectFileKind(path)` (design: Decision 3): library, book, recipe or unknown, from the ZIP's manifest entry, read with the streaming decoder. Verify with unit tests on real exported files (one of each kind, a book renamed without extension, a non-ZIP file, a ZIP without a manifest), named after `app-platform: Name without extension` and `app-platform: Not an app file`.
- [x] 1.2 Expose the after-picking part of the three flows as `restoreLibraryFromPath`, `importBookFromPath` and `importRecipeFromPath`, with the picker flows calling them. Verify that the existing import tests and journeys still pass unchanged.
- [x] 1.3 Extend `PlatformServices` with `openedFiles`, `takeOpenedFiles()` and `localCopyOfOpened(item)` (design: Decision 2), using the `recetarios/open` channel on Windows and Android and doing nothing elsewhere. Add the fake implementation in `test/helpers/fake_platform_services.dart`. Verify with `flutter analyze`.
- [x] 1.4 Add the `OpenedFiles` handler (design: Decision 2): root navigator key, `MaterialApp.router(builder:)`, one item at a time, "Abriendo archivo…" spinner, go to `/books` after a confirmed library restore, delete the copy. Add the Spanish texts `openingFile` and `fileNotRecognised` ("El archivo no es de Recetarios de Mamá.") to `app_es.arb`. Verify with widget tests using the fake platform:
  - an opened library asks for confirmation and restores only after "Aceptar" (`app-platform: Open a library`);
  - a book and a recipe start their imports;
  - an unknown file shows the error and changes nothing;
  - a second item waits for the first;
  - after a restore started inside a book, the book list shows (`app-platform: Restore while viewing a book`);
  - the copy is deleted.
- [x] 1.5 Add a Windows journey in `frontend/integration_test/`: the fake platform delivers an exported `.libro` and the book appears in the list. Verify with `flutter test integration_test -d windows`.

## 2. Windows

- [x] 2.1 In the runner (design: Decision 5): rename the window class, add the named mutex, forward to the running window with `WM_COPYDATA` and bring it forward, queue the first argument, and add the `recetarios/open` channel (`pending`, `take`) in `flutter_window.cpp`. Verify that `flutter build windows` succeeds, and with a quick local check: start the built app, then run it again with a `.libro` path. One window, and the import starts. *Done: builds; a second launch exits and one copy stays running. The hand-over to the open window could not be seen from the sandboxed shell, so it is confirmed in 4.2.*
- [x] 2.2 In `build/installer.iss`, add the `[Registry]` entries and `ChangesAssociations=yes` (design: Decision 4). Verify by building the installer with `build\build-windows.ps1 -BuildInstaller` and checking that it compiles; the installed result is checked in 4.1.
- [x] 2.3 README: opening app files from Explorer, the single running window, and the note that a program previously chosen by the user for an extension keeps priority. Verify that the README section reads correctly next to the Android one (3.2).

## 3. Android

- [x] 3.1 In `AndroidManifest.xml`, add the VIEW intent filter and `singleTask` (design: Decision 6). In `MainActivity.kt`, queue URIs from `onCreate` (fresh start only) and `onNewIntent`, add `pending`, and add `take` and `copy` (background, reusing `copyToCache`). Verify that `flutter build apk --debug` succeeds and that the Patrol suite still passes once (`patrol test -t patrol_test/android_test.dart --device emulator-5554`, deadline 15 min; stop and report if the emulator misbehaves). *Done: the debug APK builds. The Patrol run was skipped at the owner's request after the emulator's test orchestrator crashed; covered by 4.3.*
- [x] 3.2 README: "Open with" on Android and its limits: no file icon, and the app is offered for files of any type. Verify that it reads correctly.

## 4. Checks

- [x] 4.1 Run `flutter analyze` and `flutter test --concurrency=1` in `frontend/`; both must be clean.
- [x] 4.2 manual-only (`app-platform: Icon and description in Explorer`, `app-platform: Double-click a recipe file`, `app-platform: Uninstall`, `app-platform: Second file on Windows`): needs an installed build on the owner's Windows. Install the new installer, check the icon and type text of the three file kinds, double-click files with the app closed and with it open, then uninstall and confirm the association is gone.
- [x] 4.3 manual-only (`app-platform: Open a book from a file manager`, `app-platform: Large library from a file manager`, `app-platform: Second file on Android`): needs the owner's phone and file managers. Install a release APK with a raised build number. Open a `.libro`, a `.receta` and the 150 MB `.recetarios` from the file manager and from a mail or messaging attachment, with the app closed and open in the background.

## Workflow follow-up

- Archive the change once the owner has checked it.
