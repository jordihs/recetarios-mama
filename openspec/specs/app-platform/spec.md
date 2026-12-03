# app-platform Specification

## Purpose

Defines the cross-cutting constraints of the app: a local-only, single-user, Spanish-language app for Windows and Android, where it keeps its data, how stored data survives upgrades, and its settings.

## Requirements

### Requirement: Local, single-user, no login
The app SHALL work fully offline with all data on the device, SHALL NOT require any account or login, and is used by one person at a time.

#### Scenario: No network
- **WHEN** the device has no network connection
- **THEN** every feature still works

### Requirement: Spanish interface
All user-facing text and messages SHALL be in Spanish, including editor toolbar tooltips and table menus. Stored text SHALL be UTF-8 and preserve accents and ñ.

#### Scenario: Editor tooltips
- **WHEN** the user hovers a toolbar button in the content editor
- **THEN** its tooltip is in Spanish

### Requirement: Supported platforms
The app SHALL run on Windows and Android with the same features on each. Releases ship a Windows installer and an Android APK.

#### Scenario: Same library on two devices
- **WHEN** a library exported on Windows is restored on Android
- **THEN** books, recipes and images are available on Android

### Requirement: Data location
The app SHALL keep its database and images in `%LOCALAPPDATA%\recetarios-mama` on Windows, `$XDG_DATA_HOME/recetarios-mama`, and the app's private documents folder on Android.

#### Scenario: Reinstall on Windows
- **WHEN** the Windows app is reinstalled or upgraded
- **THEN** the existing library in `%LOCALAPPDATA%\recetarios-mama` is opened unchanged

### Requirement: Data survives app upgrades
Opening a library created by an older version of the app SHALL upgrade its stored data in place without losing books, chapters, recipes or images.

#### Scenario: Upgrade to the favorites version
- **WHEN** a v1.3 library is opened by v1.4
- **THEN** all content is kept and favorites start empty

### Requirement: Large operations work on Android
Bulk operations (library restore, search index rebuild) SHALL complete on Android as on desktop, including a library archive of at least 150 MB with many images: the app SHALL not close or run out of memory while picking or restoring it.

#### Scenario: Restore on Android
- **WHEN** a full library is restored on an Android device
- **THEN** it completes and the restored recipes are searchable

#### Scenario: Restore a large library on Android
- **WHEN** the user restores a `.recetarios` file of about 150 MB, picked through the Android file picker
- **THEN** the app stays open, the restore completes, and all books, recipes and images are restored

### Requirement: Settings
A settings screen SHALL let the user choose the PDF output folder, defaulting to the user's home folder. The choice SHALL persist across restarts.

#### Scenario: Change PDF folder
- **WHEN** the user picks a new PDF folder and restarts the app
- **THEN** new PDFs are saved in that folder

### Requirement: Startup feedback
While the app opens its database it SHALL show "Iniciando la aplicación…". If the database cannot be opened it SHALL show "No se ha podido abrir la base de datos." with the error, instead of a blank or crashing screen.

#### Scenario: Database cannot be opened
- **WHEN** the data folder is not writable at startup
- **THEN** the app shows the database error message

### Requirement: Retry when the library fails to load
If loading the book list fails, the home screen SHALL show the error and a "Reintentar" button that tries again.

#### Scenario: Retry after an error
- **WHEN** the book list fails to load and the user taps "Reintentar"
- **THEN** the app loads the book list again

### Requirement: Android updates install in place
Every release APK, whether published on GitHub or built locally for testing, SHALL be signed with the same app key and carry a version code not lower than the previous release's, so it installs over an installed copy without uninstalling and keeps the library. A release build or release workflow without that key SHALL fail rather than produce an APK signed with another key.

#### Scenario: Update from a GitHub release
- **WHEN** the owner installs the APK of a new GitHub release over the previous one on the phone
- **THEN** Android updates the app without asking to uninstall, and the library is still there

#### Scenario: Local test APK over a release
- **WHEN** the owner installs a locally built release APK over the version installed from GitHub
- **THEN** it installs as an update and the library is kept

#### Scenario: Release without the key
- **WHEN** a release APK is built without the signing key configured
- **THEN** the build fails with a message saying the key is missing, and no APK is produced
