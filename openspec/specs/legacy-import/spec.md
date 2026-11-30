# legacy-import Specification

## Purpose

Defines importing one legacy JSON recipe book (the original family collection, schema v2 with ordered `CONTENIDO` lists) into the library as a new book, preserving structure, order and images.

## Requirements

### Requirement: Import a legacy book
"Importar recetario antiguo" SHALL read one legacy JSON file and create one book with its introduction, nested chapters and recipes, in source order.

#### Scenario: Successful import
- **WHEN** the user picks a valid legacy JSON file
- **THEN** a new book is created and a report shows the number of chapters, recipes and imported images

#### Scenario: Invalid file
- **WHEN** the file is not valid JSON or lacks the `RECETARIO` node or its `TITULO`
- **THEN** a Spanish error is shown and the library is unchanged

### Requirement: Title collision choice
When a book with the same title already exists, the import SHALL ask whether to replace it, keep both, or cancel.

#### Scenario: Replace existing
- **WHEN** the user chooses "Reemplazar el existente"
- **THEN** the existing book with that title is deleted and the imported one takes its place

#### Scenario: Cancel
- **WHEN** the user cancels the collision dialog
- **THEN** nothing is imported

### Requirement: Introductions become ordered markdown
Each legacy introduction SHALL become one markdown document in source element order: the first title as a level-2 heading, later titles as level-3, plus paragraphs, images with captions, image galleries and tables. `NOTA` elements SHALL go to the item's note, not the body.

#### Scenario: Multiple titles
- **WHEN** an introduction has three titles interleaved with paragraphs
- **THEN** the first renders larger than the other two and all elements keep their source order

### Requirement: Recipes are mapped completely
Each legacy recipe SHALL keep its title, image, ingredient groups with optional headings, servings, preparation paragraphs and notes. Recipes missing ingredients or preparation SHALL still be imported with those sections empty.

#### Scenario: Incomplete recipe
- **WHEN** a legacy recipe has no preparation
- **THEN** it is imported with an empty preparation

### Requirement: Root-level recipes
Recipes attached directly to the legacy book root SHALL be placed in an automatically created chapter named after the book.

#### Scenario: Recipes at the root
- **WHEN** the legacy book has recipes outside any chapter
- **THEN** they appear in a chapter titled like the book

### Requirement: Image resolution
Image paths SHALL be resolved relative to the legacy file's folder (file-name match is case-insensitive) and copied into the local image store. Images that cannot be found SHALL be dropped from the content and listed in the report without aborting the import.

#### Scenario: Missing image
- **WHEN** a referenced image file does not exist
- **THEN** the import completes and the report lists that path under "Imágenes no encontradas"

### Requirement: Fallback cover images
After import, a chapter without an image SHALL get the first image found in its own introduction or its direct recipes, and a book without an image SHALL get the first such image among its top-level chapters. Recipes SHALL never receive a fallback image.

#### Scenario: Imageless chapter
- **WHEN** an imported chapter has no image but one of its recipes has one
- **THEN** the chapter's card shows that recipe's image

### Requirement: Failed import leaves no partial book
If importing the chapters or recipes fails, the partially created book SHALL be deleted.

#### Scenario: Error mid-import
- **WHEN** an error occurs while importing a chapter
- **THEN** the new book is removed and the error is shown
