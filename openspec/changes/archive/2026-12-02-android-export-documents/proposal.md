# Proposal

## Why

On Android, "Exportar biblioteca", "Exportar libro (.libro)" and "Exportar receta" save their file in the app's external files folder (`/sdcard/Android/data/<package>/files`). The phone's usual Files app hides that folder, and recent Android versions block it, so the owner cannot find the export to send or back it up without a specialised file manager. Exports should go somewhere the user can see, and the user should choose where, as on Windows.

## What Changes

- **Save dialog on Android:**
  - **Which exports:** all three, the library (`.recetarios`), a book (`.libro`) and a recipe (`.receta`).
  - **What opens:** Android's system "save document" dialog (the Storage Access Framework), as desktop opens its save dialog.
  - **Where it starts:** in the shared **Documents** folder, with the same suggested file name as on desktop.
  - **What the user can do:** change the folder or the name, or cancel. Cancelling writes nothing.
- **Never the private folder:**
  - **Android 10 and later:** if the phone has no system save dialog, the export goes straight to Documents, with no dialog and no permission.
  - **Android 7–9:** writing Documents directly needs the storage permission, which is asked for at that moment. If it is refused, or Documents cannot be written, an error is shown and nothing is saved anywhere else.
- **Same name already there:** Android keeps the existing file and saves the new one with a numbered name, e.g. `biblioteca (1).recetarios`. The confirmation message shows the name the file was actually saved under.
- **Confirmation message on Android:** it shows the saved file's name and folder (for example "Biblioteca exportada en Documents/biblioteca.recetarios") instead of a private path. On desktop it still shows the full path.
- **No change on Windows and Linux.**
- **No change to importing.** It already uses Android's document picker, so files saved in Documents can be imported directly.
- **PDFs are not part of this change.** They are opened in a viewer right after export and use their own folder setting.

## Capabilities

### New Capabilities

### Modified Capabilities
- `library-backup`: "Export the whole library", scenario "Export on Android". A save dialog starting in Documents replaces the external files folder; there is a scenario for when there is no dialog, and Android exports never go to private folders.
- `book-recipe-exchange`: "Export a book" (and, through "saved like the book export", "Export a recipe"). On Android the file is saved through the same dialog. Scenario "Export a book on Android" changes, and a scenario covers a name that is already taken.

## Impact

- **Android native code:** `MainActivity.kt` gains a small method channel:
  - it launches `ACTION_CREATE_DOCUMENT`, with `EXTRA_INITIAL_URI` set to the Documents folder;
  - it copies a finished export into the chosen document;
  - it returns the document's display name and folder;
  - without a dialog, it saves straight into Documents (MediaStore on Android 10 and later; a direct file write on Android 7–9).
  - **No new dependency.** The only new permission is `WRITE_EXTERNAL_STORAGE` with `maxSdkVersion="28"`, used only by the Android 7–9 fallback and asked for at that moment.
- **Dart:**
  - **`PlatformServices`:** the save-location call becomes a "save export" call. Desktop keeps the save dialog and writes in place. Android writes to a temporary file first, then copies it to the chosen document.
  - **Callers:** the three export flows (`library_transfer_flow.dart`, `item_transfer_flow.dart`).
  - **Test fakes:** `test/helpers/fake_platform_services.dart` and the integration harness.
- **Spanish strings:**
  - The confirmation messages keep their wording. On Android their `{path}` becomes the folder and name.
  - One new error: "No se ha podido guardar en Documentos".
- **Tests:**
  - The two Android Patrol export tests change to drive the system save dialog.
  - New Patrol tests cover a recipe export and a repeated export (numbered name).
  - Windows journeys and widget tests are adapted to the new platform call.
- **Docs:** the README architecture note on export locations.
