# Design

## Context

- **Import entry points:**
  - The three imports start from `importLibraryFlow`, `importBookFileFlow` and `importRecipeFileFlow`. Each picks a file with `PlatformServices.pickFilePath`, then works on a local path: `_confirmAndRestore`, `_importBookFile` and `_importRecipePath`.
  - On Android the picked file is a copy in `cacheDir/import/` (`MainActivity.copyToCache`), deleted afterwards with `deletePickedCopy`.
- **File kinds:** each kind is a ZIP whose manifest entry names it: `library.json`, `libro.json` or `receta.json`.
- **Windows:**
  - Inno Setup installs per machine (`PrivilegesRequired=admin`).
  - The runner is Flutter's template: `main.cpp` passes the command line to Dart as entrypoint arguments, which `main()` ignores.
  - The window class is the template's generic `FLUTTER_RUNNER_WIN32_WINDOW`.
- **Android:** `MainActivity` is `singleTop` with `taskAffinity=""`, and it already hosts the `recetarios/export` channel.
- **Constraint:** one database user at a time (app-platform "Local, single-user, no login").

## Goals / Non-Goals

**Goals:**
- One code path in Dart for "a file was opened", the same on both platforms, reusing the existing import flows unchanged after the file is picked.
- Never two app instances on one database.

**Non-Goals:**
- Linux file types.
- Per-type icons: the owner chose the app icon for all three.
- Android "Share to" (`ACTION_SEND`).
- Registering MIME types.

## Decisions

### 1. Native side keeps a queue; Dart takes from it
Both runners keep a list of opened items and expose them on a new channel, `recetarios/open`:
- **native → Dart `pending`:** a signal with no data: "something new is waiting".
- **Dart → native `take`:** returns and clears the list of items: file paths on Windows, content URIs on Android.
- **Dart → native `copy(uri)`:** Android only. It copies a content URI into `cacheDir/import/` with the existing `copyToCache`, in the background, and returns the path.

Dart calls `take` once it is ready (database open, first screen shown) and again on every `pending`. Items that arrive before Dart is ready simply wait in the queue.

*Alternative:* pass the first file as a Dart entrypoint argument and later files through the channel. That gives two paths for one thing, and Android has no entrypoint argument.

### 2. Dart: `OpenedFiles` handler
- **Platform layer:** `PlatformServices` gains `openedFiles` (a stream of the `pending` signals), `takeOpenedFiles()` and `localCopyOfOpened(item)`. `localCopyOfOpened` returns the path unchanged on Windows and calls `copy` on Android. The fake platform in tests implements these.
- **Where it lives:** a `ConsumerStatefulWidget`, wrapped around the router's child through `MaterialApp.router(builder:)`. That gives it a `WidgetRef` for the flows. Its dialogs use the root navigator's context, through a `GlobalKey<NavigatorState>` passed to `GoRouter(navigatorKey:)`.
- **One file at a time:** items are handled in order, each after the previous one has finished.
- **For each item:**
  1. Under the existing spinner (`showImportProgress`, "Abriendo archivo…"), it makes the local copy and detects the kind.
  2. It runs the matching flow's after-picking part: `_confirmAndRestore`, `_importBookFile` or `_importRecipePath`. These are made public as `restoreLibraryFromPath`, `importBookFromPath` and `importRecipeFromPath`.
  3. It deletes the copy with `deletePickedCopy`, which acts only on Android.
- **After a confirmed library restore:** the handler goes to `/books`, because the screen underneath may show a book that no longer exists.

### 3. Detecting the kind from content
- **How:** `detectFileKind(path)` opens the ZIP with the streaming decoder already used for restores (`InputFileStream` + `decodeStream`). Only the central directory is read. It returns library, book or recipe according to which manifest entry is present.
- **Anything else:** a ZIP with none of them, a file that isn't a ZIP, or one that can't be read is treated as unknown. That shows "El archivo no es de Recetarios de Mamá." in the usual error dialog.
- **Why content and not the name:** Android content URIs often carry no extension, and a renamed file still works.

### 4. Windows: installer registry entries
Inno `[Registry]` entries under `HKA\Software\Classes`, plus `ChangesAssociations=yes`:
- **The extensions:** `.recetarios`, `.libro` and `.receta` point to the ProgIDs `RecetariosMama.Biblioteca`, `RecetariosMama.Libro` and `RecetariosMama.Receta`. Flag `uninsdeletevalue`.
- **Each ProgID:** its default value is the Spanish description. It has `DefaultIcon` = `"{app}\recetarios.exe",0` and `shell\open\command` = `"{app}\recetarios.exe" "%1"`. Flag `uninsdeletekey`.

If the user once chose another program for one of these extensions, Windows keeps that choice (UserChoice). That's acceptable and documented in the README.

### 5. Windows: single instance in the runner
- **Unique window class:** rename the class to `RECETARIOS_MAMA_WINDOW`, so other Flutter apps' windows can't be mistaken for ours.
- **Check at startup:** `main.cpp` creates the named mutex `Local\RecetariosMama`.
- **If it already exists:**
  1. Find the window by class, retrying for up to 5 s in case the first copy is still starting.
  2. Send it the file path, or an empty string, with `WM_COPYDATA`.
  3. Restore it if minimised, and call `SetForegroundWindow`. This is allowed because the second process is the foreground one.
  4. Exit without starting Flutter.
- **Otherwise:** the first file argument, if any, goes into `FlutterWindow`'s queue.
- **In the running window:** `MessageHandler` handles `WM_COPYDATA` by queueing the path and invoking `pending`.

*Alternative:* the `windows_single_instance` package. It's a niche dependency for about 60 lines of Win32 code.

### 6. Android: VIEW filter and singleTask
- **Intent filter:** `ACTION_VIEW`, category `DEFAULT`, scheme `content`, MIME type `*/*`, plus a second filter without a MIME type for intents that carry none.
- **Why `*/*`:** the first version accepted only `application/octet-stream` and `application/zip`. In the owner's phone check, Files by Google reported "none of your apps can open this file", so it reports these files with some other type. The cost is that the app is offered for photos and documents too.
- **Launch mode:** becomes `singleTask`. A VIEW from another app then reuses our one activity (`onNewIntent`), instead of starting a second activity, and with it a second Flutter engine, in the caller's task.
- **No Flutter deep linking:** the manifest sets `flutter_deeplinking_enabled` to `false`. Otherwise Flutter hands the VIEW intent's `content://` URI to the router as a route, and the owner's phone check showed "Page Not Found" behind the import.
- **Intents:** `MainActivity` queues the URI of a VIEW intent from `onCreate` (only on a fresh start, not a recreation) and from `onNewIntent`, and invokes `pending` if the engine is up.

## Risks / Trade-offs

- **The app is offered for any file on Android.** → Opening the wrong file shows the clear error and changes nothing.
- **`singleTask` changes how the activity is launched.** → The Patrol suite runs through the instrumentation runner, which still launches the activity normally. Run the Android suite once.
- **A file opened during an edit:**
  - A book or recipe import doesn't touch the open screen.
  - A library restore asks for confirmation first, and its text already says everything is replaced.
- **Copy time:** on Android, copying a 150 MB file takes a few seconds. → It happens under the "Abriendo archivo…" spinner, so the app doesn't look frozen.

## Migration Plan

- Installing the new version over the old one adds the registry entries. No data changes.
- Rollback means uninstalling, which removes the entries.
