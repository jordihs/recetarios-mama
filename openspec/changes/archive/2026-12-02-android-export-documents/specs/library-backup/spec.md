# Spec Delta

## MODIFIED Requirements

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
