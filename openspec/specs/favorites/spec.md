# favorites Specification

## Purpose

Defines a personal quick-access shortlist of chapters and recipes, reachable from the home screen, without moving or copying the items themselves.

## Requirements

### Requirement: Heart toggle on chapters and recipes
Every chapter and recipe SHALL show a heart toggle (outline when not a favorite, filled when it is) on its list row or card and in its detail view's top bar. Books SHALL NOT be favoritable. The toggle state SHALL be consistent everywhere the item appears.

#### Scenario: Favorite a recipe
- **WHEN** the user taps the outline heart on a recipe
- **THEN** the heart fills everywhere that recipe is shown and the recipe appears in Favorites

#### Scenario: Unfavorite
- **WHEN** the user taps a filled heart
- **THEN** the heart becomes an outline and the item leaves Favorites

#### Scenario: No heart on books
- **WHEN** viewing a book card or a book's page
- **THEN** no heart toggle is offered

### Requirement: Favorites entry on the home screen
The home screen SHALL always show a Favorites entry above the book list, about half a book card's height, with the app logo and "Favoritos". It is not editable, deletable or reorderable, and is shown even with no favorites and no books.

#### Scenario: Empty library
- **WHEN** the library has no books
- **THEN** the Favorites entry is still shown

### Requirement: Favorites screen with two tabs
Opening Favorites SHALL show "Recetas" and "Capítulos" tabs, with "Recetas" selected. The Recipes tab SHALL list compact title rows; the Chapters tab SHALL list cards with thumbnail and title. Each tab SHALL show its own Spanish empty state.

#### Scenario: Default tab
- **WHEN** the user opens Favorites from the home screen
- **THEN** the Recipes tab is selected and shows compact rows

#### Scenario: Empty chapters tab
- **WHEN** the user opens the Chapters tab with no favorite chapters
- **THEN** "Todavía no tienes capítulos favoritos." is shown

### Requirement: Favorites ordering
Each tab SHALL keep its own manual order, independent of the other tab and of the items' order in their books. A newly favorited item SHALL go to the top. Users SHALL reorder by dragging a row's drag handle; the order persists across restarts.

#### Scenario: New favorite on top
- **WHEN** the user favorites a third recipe
- **THEN** it is listed first in the Recipes tab

#### Scenario: Drag to reorder
- **WHEN** the user drags a favorite by its handle to another position
- **THEN** the new order is kept after restarting the app

### Requirement: Opening a favorite and coming back
Selecting a favorite SHALL open the item at its real location in its book. Going back SHALL return to Favorites on the same tab and scroll position, so the item is still in view. Navigation inside the opened item SHALL behave normally.

#### Scenario: Back from a deep recipe
- **WHEN** the user scrolls down Favorites, opens a recipe nested several chapters deep, and presses back
- **THEN** Favorites is shown with that recipe still in view, not the recipe's parent chapter

#### Scenario: Drill down from a favorite chapter
- **WHEN** the user opens a favorite chapter, then one of its recipes, then presses back twice
- **THEN** the first back shows the chapter and the second shows Favorites

### Requirement: Favorites follow deletions
Deleting a chapter or recipe (directly or through a parent) SHALL remove it from Favorites.

#### Scenario: Delete a favorite recipe
- **WHEN** a favorited recipe is deleted from its chapter
- **THEN** it no longer appears in Favorites
