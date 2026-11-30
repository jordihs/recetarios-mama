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
Opening a book or chapter SHALL show its full presentation content and note at the top, followed by its chapters (or subchapters) and, for a chapter, its recipes.

#### Scenario: Open a chapter
- **WHEN** the user opens a chapter
- **THEN** its introduction is rendered in full, then its subchapters, then its recipe list

#### Scenario: Book without chapters
- **WHEN** the user opens a book that has no chapters
- **THEN** a Spanish empty-state message is shown with the add-chapter action

### Requirement: Recipe list modes
A chapter's recipe list SHALL default to a detailed view (thumbnail, title, description) and offer a "Solo títulos" switch for a compact title-only list. The choice applies to that chapter for the current session.

#### Scenario: Switch to titles only
- **WHEN** the user turns on "Solo títulos"
- **THEN** recipes are listed as compact title rows, and turning it off restores the detailed rows

### Requirement: Read-only recipe view
Opening a recipe SHALL show it read-only, in this order: image, introduction, ingredients (servings and groups with their headings), preparation, and note.

#### Scenario: Section order
- **WHEN** the user opens a recipe with all sections filled
- **THEN** introduction appears above ingredients, and ingredients above preparation

#### Scenario: Grouped ingredients
- **WHEN** a recipe has ingredient groups with headings and a servings value
- **THEN** each group is shown under its heading and "Para N personas" is shown
