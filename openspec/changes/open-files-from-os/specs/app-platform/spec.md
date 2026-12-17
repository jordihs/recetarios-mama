# Spec Delta

## ADDED Requirements

### Requirement: Windows knows the app's files
The Windows installer SHALL register `.recetarios`, `.libro` and `.receta` as files of the app, shown with the app's icon and the descriptions "Biblioteca de Recetarios de Mamá", "Libro de Recetarios de Mamá" and "Receta de Recetarios de Mamá". Opening one SHALL open it in the app. Uninstalling SHALL remove the registration.

#### Scenario: Icon and description in Explorer
- **WHEN** the app is installed and the user looks at a `.libro` file in Explorer
- **THEN** it shows the app's icon and its type reads "Libro de Recetarios de Mamá"

#### Scenario: Double-click a recipe file
- **WHEN** the user double-clicks a `.receta` file
- **THEN** the app opens and starts importing that recipe

#### Scenario: Uninstall
- **WHEN** the app is uninstalled
- **THEN** the three extensions are no longer associated with it

### Requirement: Open files from other Android apps
On Android, the app SHALL be offered when the user opens a file from a file manager, mail or messaging app, and opening a file with it SHALL import that file. The file is read in pieces, never whole in memory, as for files picked inside the app.

#### Scenario: Open a book from a file manager
- **WHEN** the user taps a `.libro` file in a file manager and chooses the app
- **THEN** the app opens and starts importing that book

#### Scenario: Large library from a file manager
- **WHEN** the user opens a `.recetarios` file of about 150 MB with the app
- **THEN** the app stays open and asks to confirm the restore

### Requirement: Opening a file runs its import
When a file is opened from the operating system, the app SHALL recognise its kind from its content, not its name, and run that kind's import with its usual questions: a library asks to confirm replacing everything, a book asks what to do if it already exists, a recipe asks where to put it. A file of no known kind SHALL show "El archivo no es de Recetarios de Mamá." and change nothing.

#### Scenario: Open a library
- **WHEN** a `.recetarios` file is opened from the system
- **THEN** the app asks to confirm replacing the whole library, and restores it only after "Aceptar"

#### Scenario: Name without extension
- **WHEN** another app hands over a book file whose name has no extension
- **THEN** the app still recognises it as a book and imports it

#### Scenario: Not an app file
- **WHEN** a photo or other unrelated file is opened with the app
- **THEN** the app shows "El archivo no es de Recetarios de Mamá." and the library is unchanged

#### Scenario: Restore while viewing a book
- **WHEN** a library file is opened while the user is inside a book and the restore is confirmed
- **THEN** after the restore the app shows the book list

### Requirement: One running app
Opening a file while the app is already running SHALL hand the file to the running app and bring its window forward. It SHALL NOT start a second copy that uses the same database.

#### Scenario: Second file on Windows
- **WHEN** the app is open and the user double-clicks a `.receta` file
- **THEN** no second window appears, and the open window comes forward and starts importing the recipe

#### Scenario: Second file on Android
- **WHEN** the app is open in the background and the user opens a `.libro` file with it from a file manager
- **THEN** the same app comes forward and starts importing the book
