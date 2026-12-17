# Proposal

## Why

The app's files (`.recetarios`, `.libro`, `.receta`) are unknown to Windows and Android. In Explorer they have no icon and no owner. Opening one does nothing useful, and a family member who receives a recipe can't tell what it is or how to open it. Today the only way to use one is to start the app and go through its import menu.

## What Changes

- **Windows file types:** the installer registers the three extensions for the app, with the app's icon and a Spanish description ("Biblioteca de Recetarios de Mamá", "Libro de Recetarios de Mamá", "Receta de Recetarios de Mamá"). Double-clicking a file opens the app with it. Uninstalling removes the registration.
- **Android "Open with":** the app appears as a choice when the user opens a file from a file manager, a mail attachment or a messaging app.
  - **Limit:** Android has no way for an app to claim a file extension or give files an icon. File managers choose icons from the file's MIME type, and these files have no registered MIME type. Each app reports them with a different type, so the app is offered for files of any type.
- **Opening a file imports it:**
  - The app reads the file to find out what kind it is, then runs the same import it already has for that kind, with its usual questions:
    - a library asks for confirmation before replacing everything;
    - a book asks what to do if it already exists;
    - a recipe asks where to put it.
  - A file that isn't one of the app's files shows an error.
- **One running app:**
  - Opening a file while the app is already running hands the file to that window, instead of starting a second copy against the same database.
  - On Windows this is a new single-instance check.
  - On Android the app's screen already runs as a single instance; this change makes that explicit for files opened from other apps.

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `app-platform`: adds opening the app's files from the operating system (Windows file types with icon, Android "Open with") and a single running instance.

## Impact

- **Installer:** `build/installer.iss` gets registry entries for the three extensions and refreshes Explorer's file associations.
- **Windows runner:** `frontend/windows/runner/` (`main.cpp`, `flutter_window.cpp`) gets the single-instance check and forwards opened files to the running window, then to Dart over a method channel.
- **Android:**
  - `AndroidManifest.xml`: `VIEW` intent filter; the launch mode becomes `singleTask`.
  - `MainActivity.kt`: copies the opened document into the cache with the existing `copyToCache` and hands the path to Dart.
- **Dart:**
  - a small "opened files" service: it receives paths, detects the file kind from the ZIP contents, and starts the matching import flow;
  - the import flows (`library_transfer_flow.dart`, `item_transfer_flow.dart`) get an entry point that takes a path instead of picking a file.
- **No new dependencies. Linux is out of scope:** it has no installer to register file types.
