# Design

## Context

`RecipeViewScreen` builds its `AppBar` with a list of `actions`: `FavoriteToggle` plus four `IconButton`s, shown only when not editing and once the recipe has loaded. The home page and the book and chapter cards already use a `MenuAnchor` with an `IconButton(Icons.more_vert)` and `MenuItemButton`s.

## Goals / Non-Goals

**Goals:**
- More of the recipe title shows on phones.
- The page looks and works the same on every platform.

**Non-Goals:**
- Wrapping the title onto two lines.
- Changing the book or chapter pages.
- New actions.

## Decisions

### 1. Which actions stay as buttons
Favorite and "Editar" stay visible: they are the ones used while reading or tidying recipes. Print, export and delete are occasional, and delete is better one step away anyway.

### 2. The menu
- **Pattern:** the same `MenuAnchor` as `book_list_screen.dart`, a `more_vert` button with the localized "Mostrar menú" tooltip.
- **Items:** `MenuItemButton`s for "Imprimir" (`Icons.print`), "Exportar receta" (`Icons.ios_share`) and "Eliminar receta" (`Icons.delete_outline`).
- **What they call:** the existing `printRecipeFlow`, `exportRecipeFileFlow` and `confirmAndDeleteRecipe`, unchanged.
- **Alternative considered:** `PopupMenuButton`. Rejected, to keep the app on one menu widget.

### 3. Same on all platforms
There is no width check (`LayoutBuilder`). One layout means one set of tests. The extra click on desktop is a small cost.

### 4. Tests that tapped the old buttons
The harness's existing `openAppBarMenu()` taps the ⋮ button inside the current `AppBar`, so it opens the recipe page's menu too. No new helper is needed. Journeys and Patrol tests call it, then tap the menu item by its text instead of `tapTooltip('Imprimir')` and so on.

## Risks / Trade-offs

- **Users have to learn the new place:** the labels are unchanged and the menu is the same as on the home page.
- **"Imprimir" is now text in a menu:** journeys that tap it inside the print dialog already narrow it to the `AlertDialog`, so they keep working.
