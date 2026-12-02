# library-backup Specification

## Purpose

Defines exporting the entire library to a single `.recetarios` file and restoring it, for backup and for moving the collection between devices (e.g. Windows to Android).

## Requirements

### Requirement: Export the whole library
"Exportar biblioteca" SHALL write one `.recetarios` file (ZIP, format version 2) with all books, chapters, recipes, notes, ordering and referenced images, saved through a save dialog suggesting `biblioteca.recetarios` (on Android, the system one, opening in the shared Documents folder). Cancelling SHALL write nothing. On Android it SHALL never be saved in the app's private folders: with no save dialog, it goes straight to Documents.

#### Scenario: Export on desktop
- **WHEN** the user exports on Windows or Linux
- **THEN** a save dialog suggests `biblioteca.recetarios` and the file is written where the user chooses

#### Scenario: Export on Android
- **WHEN** the user exports on Android and accepts the save dialog without changes
- **THEN** `biblioteca.recetarios` is written to the shared Documents folder, visible in the phone's Files app, and the message names the folder and file

#### Scenario: No save dialog on Android
- **WHEN** the user exports on an Android device that has no system save dialog
- **THEN** `biblioteca.recetarios` (numbered if the name is taken) is written directly to the shared Documents folder and the message names it; if Documents cannot be written, an error is shown and nothing is saved elsewhere

#### Scenario: Cancel an export on Android
- **WHEN** the user cancels the Android save dialog
- **THEN** no file is written and no confirmation is shown

### Requirement: Restore replaces the whole library
"Importar biblioteca" SHALL warn that the entire current library will be replaced and proceed only on confirmation. A successful restore SHALL make books, chapters, recipes, order and images equivalent to the exported ones and rebuild search. While it runs, a spinner with "Importando biblioteca…" SHALL be shown, which the user cannot dismiss, until it succeeds or fails.

#### Scenario: Confirmed restore
- **WHEN** the user picks a `.recetarios` file and confirms
- **THEN** the previous library is gone and the restored one is shown

#### Scenario: Cancelled restore
- **WHEN** the user cancels the confirmation
- **THEN** the existing library is untouched

#### Scenario: Progress while restoring
- **WHEN** the user confirms a restore
- **THEN** a spinner with "Importando biblioteca…" shows until the restore ends, and then it closes and the result message is shown (success or error)

### Requirement: Invalid archives are rejected safely
An archive without `library.json`, or with a format version other than 2, SHALL be rejected with a Spanish error and the current library left unchanged.

#### Scenario: Old format
- **WHEN** the archive declares format version 1
- **THEN** "Versión de archivo no compatible" is shown and nothing changes

### Requirement: Favorites are not part of the archive
Favorites SHALL NOT be exported. Restoring a library SHALL remove all existing favorites.

#### Scenario: Restore clears favorites
- **WHEN** a library is restored
- **THEN** the Favorites screen is empty in both tabs

### Requirement: Restore works from Android file pickers
Restoring SHALL work with files picked through Android's document picker (content URIs), not only real file paths.

#### Scenario: Pick from Downloads on Android
- **WHEN** the user picks a `.recetarios` file from the Android file picker
- **THEN** the library is restored

### Requirement: Restore archives from older app versions
Restoring SHALL accept format-2 archives written by earlier versions of the app, including ones without item ids, with subchapters under a `children` key, with ingredients stored in the old text form, or with the literal text "None" for a missing image. Items without ids get new ones; unreadable ingredients become an empty list; "None" images are treated as no image.

#### Scenario: Archive from the Python-era app
- **WHEN** the user restores a `.recetarios` file exported by the pre-1.3 app
- **THEN** all its books, chapters, recipes and images are restored
