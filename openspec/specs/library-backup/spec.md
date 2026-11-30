# library-backup Specification

## Purpose

Defines exporting the entire library to a single `.recetarios` file and restoring it, for backup and for moving the collection between devices (e.g. Windows to Android).

## Requirements

### Requirement: Export the whole library
"Exportar biblioteca" SHALL write one `.recetarios` file (ZIP, format version 2) containing all books, chapters, recipes, notes, ordering and every referenced image.

#### Scenario: Export on desktop
- **WHEN** the user exports on Windows or Linux
- **THEN** a save dialog suggests `biblioteca.recetarios` and the file is written where the user chooses

#### Scenario: Export on Android
- **WHEN** the user exports on Android
- **THEN** `biblioteca.recetarios` is written to the app's external files folder (reachable over USB) and the path is shown

### Requirement: Restore replaces the whole library
"Importar biblioteca" SHALL warn that the entire current library will be replaced and proceed only on confirmation. A successful restore SHALL make books, chapters, recipes, order and images equivalent to the exported ones and rebuild search.

#### Scenario: Confirmed restore
- **WHEN** the user picks a `.recetarios` file and confirms
- **THEN** the previous library is gone and the restored one is shown

#### Scenario: Cancelled restore
- **WHEN** the user cancels the confirmation
- **THEN** the existing library is untouched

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
