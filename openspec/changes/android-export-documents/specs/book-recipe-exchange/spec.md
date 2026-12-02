# Spec Delta

## MODIFIED Requirements

### Requirement: Export a book
"Exportar libro (.libro)", in a book's menu and on the book's page, SHALL write one `.libro` file containing that book with its chapters, sub-chapters, recipes, notes, order and every image they reference, and nothing else from the library. It SHALL be saved like the library export, through a save dialog (on Android, opening in the shared Documents folder), suggesting the book's title as the file name.

#### Scenario: Export a book on desktop
- **WHEN** the user exports the book "Arroces" on Windows
- **THEN** a save dialog suggests "Arroces.libro" and the file is written where the user chooses, holding only that book and its images

#### Scenario: Export from the book page
- **WHEN** the user opens a book and taps its "Exportar libro (.libro)" button
- **THEN** the save dialog suggests the book's title with the `.libro` extension, as from the book's menu; chapter pages have no such button

#### Scenario: Export a book on Android
- **WHEN** the user exports a book on Android and accepts the save dialog without changes
- **THEN** the `.libro` file is written to the shared Documents folder and the message names the folder and file

#### Scenario: Name already taken on Android
- **WHEN** the user exports on Android to Documents, where a file with the suggested name already exists
- **THEN** the existing file is kept, the new one is saved under a numbered name (e.g. "Cocina (1).libro"), and the message shows that name

### Requirement: Export a recipe
The recipe view's "Exportar receta" action SHALL write one `.receta` file containing that recipe and every image it references, plus its origin: its book and the path of chapters down to its own, each with its id and title. It SHALL be saved like the book export, suggesting the recipe's title as the file name.

#### Scenario: Export a recipe
- **WHEN** the user exports the recipe "Paella" from the sub-chapter "Paellas" of the chapter "Arroces" in the book "Cocina"
- **THEN** a file "Paella.receta" is written, holding the recipe, its images, and the origin "Cocina" › "Arroces" › "Paellas"

#### Scenario: Export a recipe on Android
- **WHEN** the user exports a recipe on Android and accepts the save dialog without changes
- **THEN** the `.receta` file is written to the shared Documents folder and the message names the folder and file
