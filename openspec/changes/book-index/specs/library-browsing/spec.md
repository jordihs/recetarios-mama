# Spec Delta

## MODIFIED Requirements

### Requirement: Book and chapter pages show their introduction
Opening a book or chapter SHALL show its full presentation content and note at the top, followed, for a book, by its index and then its chapters, and for a chapter, by its subchapters and then its recipes.

#### Scenario: Open a chapter
- **WHEN** the user opens a chapter
- **THEN** its introduction is rendered in full, then its subchapters, then its recipe list

#### Scenario: Book without chapters
- **WHEN** the user opens a book that has no chapters
- **THEN** a Spanish empty-state message is shown with the add-chapter action

#### Scenario: Open a book
- **WHEN** the user opens a book with a presentation and chapters
- **THEN** its presentation is rendered in full, then its "Índice", then its chapter cards

## ADDED Requirements

### Requirement: Book index
The book page SHALL show an "Índice" generated from the book's contents and never edited: every chapter, sub-chapter and recipe in screen order (each chapter, then its sub-chapters, then its own recipes), indented one step per level below its parent. Tapping an entry SHALL open that chapter or recipe. Changes to the book's chapters or recipes SHALL show in the index at once. Books without chapters and chapter pages SHALL show no index.

#### Scenario: Indented entries in order
- **WHEN** the user opens a book whose chapter "Setas" holds a sub-chapter "Boletus" with the recipe "Boletus a la plancha", and the recipe "Setas al ajillo" of its own, and expands "Setas" and "Boletus"
- **THEN** the index lists "Setas", "Boletus", "Boletus a la plancha" and "Setas al ajillo" in that order, each recipe indented further than the chapter holding it, and "Boletus" indented further than "Setas"

#### Scenario: Open a chapter from the index
- **WHEN** the user expands a chapter in the index and taps a sub-chapter's title
- **THEN** that sub-chapter's page opens, and going back returns to the book page

#### Scenario: Open a recipe from the index
- **WHEN** the user taps a recipe's title in the expanded index
- **THEN** that recipe's view opens, and going back returns to the book page with the same levels still expanded

#### Scenario: Index follows the contents
- **WHEN** the user adds or renames a recipe inside a chapter and returns to the book page
- **THEN** the index shows the recipe with its new title in its place, with no editing of the index

#### Scenario: No index without chapters
- **WHEN** the user opens a book without chapters, or opens a chapter
- **THEN** no "Índice" is shown

### Requirement: Collapsible index levels
The book page's index SHALL start collapsed, showing only top-level chapters. Each chapter with sub-chapters or recipes SHALL have a control that expands or collapses its direct contents, separate from tapping its title, which opens the chapter. Expanded levels SHALL stay expanded while the book page is open, including after returning from a chapter or recipe; opening the book again SHALL start collapsed.

#### Scenario: Collapsed by default
- **WHEN** the user opens a book whose chapters hold sub-chapters and recipes
- **THEN** the index shows only the top-level chapters, each with contents showing an expand control

#### Scenario: Expand and collapse
- **WHEN** the user expands a chapter, then expands one of its sub-chapters, then collapses the chapter
- **THEN** the chapter's sub-chapters and recipes appear one level at a time, and collapsing the chapter hides everything under it

#### Scenario: Reopening the book
- **WHEN** the user leaves the book to the book list and opens it again
- **THEN** the index is collapsed again
