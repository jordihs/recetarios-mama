# Spec Delta

## Purpose

Defines the cross-cutting constraints of the app: a local-only, single-user, Spanish-language app for Windows, Linux and Android, where it keeps its data, how stored data survives upgrades, and its settings.

## ADDED Requirements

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
The app SHALL run on Windows, Linux and Android with the same features on each. Releases ship a Windows installer and an Android APK.

#### Scenario: Same library on two devices
- **WHEN** a library exported on Windows is restored on Android
- **THEN** books, recipes and images are available on Android

### Requirement: Data location
The app SHALL keep its database and images in `%LOCALAPPDATA%\recetarios-mama` on Windows, `$XDG_DATA_HOME/recetarios-mama` (or `~/.local/share/recetarios-mama`) on Linux, and the app's private documents folder on Android.

#### Scenario: Reinstall on Windows
- **WHEN** the Windows app is reinstalled or upgraded
- **THEN** the existing library in `%LOCALAPPDATA%\recetarios-mama` is opened unchanged

### Requirement: Data survives app upgrades
Opening a library created by an older version of the app SHALL upgrade its stored data in place without losing books, chapters, recipes or images.

#### Scenario: Upgrade to the favorites version
- **WHEN** a v1.3 library is opened by v1.4
- **THEN** all content is kept and favorites start empty

### Requirement: Large operations work on Android
Bulk operations (library restore, search index rebuild) SHALL complete on Android as on desktop.

#### Scenario: Restore on Android
- **WHEN** a full library is restored on an Android device
- **THEN** it completes and the restored recipes are searchable

### Requirement: Settings
A settings screen SHALL let the user choose the PDF output folder, defaulting to the user's home folder. The choice SHALL persist across restarts.

#### Scenario: Change PDF folder
- **WHEN** the user picks a new PDF folder and restarts the app
- **THEN** new PDFs are saved in that folder
