# recipe-search Specification

## Purpose

Defines full-text search across every recipe in the library, so a recipe can be found by its words without knowing which book or chapter holds it.

## Requirements

### Requirement: Search recipe text
Search SHALL match whole words in a recipe's title, introduction, preparation and note (formatting and image references are ignored). It SHALL be case-insensitive and accent-insensitive. Ingredients are not searched.

#### Scenario: Match in preparation
- **WHEN** the user searches for a word that appears only in one recipe's preparation
- **THEN** that recipe is listed

#### Scenario: Accents and case ignored
- **WHEN** the user searches "PAELLA" or "champinon"
- **THEN** recipes containing "Paella" or "champiñón" are found

### Requirement: Results show location and open the recipe
Results SHALL be ranked by relevance (at most 50), each showing the recipe title, its "book › chapter" location and a text snippet. Selecting a result SHALL open that recipe read-only.

#### Scenario: Open a result
- **WHEN** the user taps a search result
- **THEN** the recipe view opens for that recipe

### Requirement: Search as you type
Search SHALL run shortly after the user stops typing and on submit. An empty query SHALL show no results, and a query with no matches SHALL show a Spanish "no results" message.

#### Scenario: No matches
- **WHEN** the query matches no recipe
- **THEN** "No se han encontrado recetas para «…»" is shown

### Requirement: Index stays in sync
Creating, editing, deleting (directly or via a parent) and importing recipes SHALL keep search results current without user action.

#### Scenario: Deleted recipe disappears
- **WHEN** a recipe is deleted, or its chapter or book is deleted
- **THEN** it no longer appears in search results
