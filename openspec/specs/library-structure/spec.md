# library-structure Specification

## Purpose

Defines the content hierarchy of the library: books containing nested chapters, chapters containing recipes, and how users create, edit, delete and order them.

## Requirements

### Requirement: Book management
Users SHALL be able to create, edit and delete books. A book has a title (required), an optional cover image, optional rich-content presentation and an optional note.

#### Scenario: Create a book
- **WHEN** the user taps "Añadir libro", enters a title and saves
- **THEN** the book is stored and appears at the end of the book list

#### Scenario: Title is required
- **WHEN** the user tries to save a book with an empty title
- **THEN** the form is not saved and shows "El título es obligatorio"

### Requirement: Nested chapters
A chapter SHALL belong to exactly one book and MAY belong to a parent chapter, to any depth. Chapters at every level SHALL support the same actions as top-level chapters.

#### Scenario: Add a subchapter
- **WHEN** the user is inside a chapter and taps "Añadir capítulo"
- **THEN** the new chapter is created as a child of the current chapter, not at the book's top level

### Requirement: Recipes belong to chapters
Every recipe SHALL belong to exactly one chapter. Users SHALL be able to create recipes in a chapter and delete them.

#### Scenario: New recipe opens in edit mode
- **WHEN** the user taps "Añadir receta" in a chapter and enters a title
- **THEN** the recipe is created in that chapter and opens directly in edit mode

### Requirement: Cascading deletion with confirmation
Deleting a book, chapter or recipe SHALL require confirmation. Deleting a book or chapter SHALL also delete everything inside it.

#### Scenario: Delete a chapter
- **WHEN** the user confirms deleting a chapter
- **THEN** the chapter, its subchapters and all their recipes are removed, including any favorites pointing at them

#### Scenario: Cancel deletion
- **WHEN** the user cancels the delete confirmation
- **THEN** nothing is removed

### Requirement: Manual ordering
Books, chapters (within their parent) and recipes (within their chapter) SHALL keep a user-defined order that lists and PDF output follow. New items are appended at the end; imports preserve source order.

#### Scenario: Reorder books or chapters
- **WHEN** the user picks "Subir" or "Bajar" in a book or chapter card's menu
- **THEN** the item swaps places with its neighbour and the order persists across restarts

#### Scenario: Reorder recipes in a chapter
- **WHEN** the user drags a recipe row by its drag handle to a new position
- **THEN** the recipes are saved in the new order
