# library-browsing Specification

## Purpose

Defines how books, chapters and recipes are presented for browsing, from the home screen down to the read-only recipe view, on screens from phone to desktop size.

## Requirements

### Requirement: Home screen lists books
The app SHALL open directly on the book list, with no login. Each book is shown as a card with its title and cover image when present. A Favorites entry is shown above the books (see the favorites capability).

#### Scenario: App start
- **WHEN** the app starts
- **THEN** the book list is shown in the user's order

#### Scenario: Empty library
- **WHEN** there are no books
- **THEN** a Spanish empty-state message is shown, and the Favorites entry is still visible

### Requirement: Responsive card grid
Book and chapter cards SHALL be laid out in a grid whose column count adapts to the available width, from one column on a phone to several on a desktop.

#### Scenario: Narrow vs wide window
- **WHEN** the window is phone-width
- **THEN** the grid shows one column, and on a wide desktop window it shows four or more

### Requirement: Card text truncation
Card titles and descriptions that do not fit SHALL be truncated with an ellipsis. Cards without an image SHALL give the image's space to text.

#### Scenario: Long title
- **WHEN** a title is longer than the card allows
- **THEN** it is cut with an ellipsis instead of overflowing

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

### Requirement: Recipe list modes
A chapter's recipe list SHALL default to a detailed view (thumbnail, title, description) and offer a "Solo títulos" switch for a compact title-only list. The choice applies to that chapter for the current session. The list's header (title, add-recipe action and the switch with its label) SHALL fit the screen width: when it doesn't fit on one line it continues on a second line instead of overflowing.

#### Scenario: Switch to titles only
- **WHEN** the user turns on "Solo títulos"
- **THEN** recipes are listed as compact title rows, and turning it off restores the detailed rows

#### Scenario: Header on a phone
- **WHEN** a chapter with recipes is shown on a phone-width screen
- **THEN** "Recetas", the add-recipe action, the switch and "Solo títulos" are all fully visible, with nothing cut off

#### Scenario: Header on a wide screen
- **WHEN** a chapter with recipes is shown on a desktop-width window
- **THEN** the whole header is on one line

### Requirement: Read-only recipe view
Opening a recipe SHALL show it read-only, in this order: image, introduction, ingredients (servings and groups with their headings), preparation, and note.

#### Scenario: Section order
- **WHEN** the user opens a recipe with all sections filled
- **THEN** introduction appears above ingredients, and ingredients above preparation

#### Scenario: Grouped ingredients
- **WHEN** a recipe has ingredient groups with headings and a servings value
- **THEN** each group is shown under its heading and "Para N personas" is shown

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

### Requirement: Recipe page actions
The recipe page's top bar SHALL show only the favorite toggle and "Editar" as buttons, plus a ⋮ menu with "Imprimir", "Exportar receta" and "Eliminar receta", which act as before. The recipe's title SHALL use the rest of the bar. While editing, the bar SHALL show none of these actions.

#### Scenario: Actions on the recipe page
- **WHEN** the user opens a recipe
- **THEN** the bar shows the favorite toggle, "Editar" and a ⋮ menu button, and no separate "Imprimir", "Exportar receta" or "Eliminar receta" buttons

#### Scenario: Actions from the menu
- **WHEN** the user opens the ⋮ menu on a recipe and chooses "Imprimir", "Exportar receta" or "Eliminar receta"
- **THEN** the same print dialog, export, or delete confirmation opens as before

#### Scenario: Longer title on a phone
- **WHEN** a recipe titled "Tortilla de patatas con cebolla" is opened on a phone-sized screen (360 px wide)
- **THEN** the title shows at least "Tortilla de" (with five buttons it showed about five letters)
