# Proposal

## Why

On a phone, the recipe page's top bar holds five icon buttons: favorite, "Imprimir", "Exportar receta", "Editar" and "Eliminar receta". They take most of the bar's width, so the recipe's title is cut to about five letters. The owner reads recipes mostly on Android.

## What Changes

- **Recipe page top bar:**
  - **Stays visible:** favorite and "Editar", the actions used most.
  - **Moves into a ⋮ menu:** "Imprimir", "Exportar receta" and "Eliminar receta". It is the same kind of menu as the home page's, with the same labels and the same behaviour once chosen.
- **The title** gets the width freed by the three buttons, so it shows far more of the name. It still ends in "…" if it doesn't fit.
- **On every platform:** Windows and Linux get the same menu, so the page is the same everywhere.
- **Edit mode** is unchanged: it shows no action buttons.
- **No change** to the book and chapter pages. They have three and two buttons, which leaves room for their titles.

## Capabilities

### New Capabilities

### Modified Capabilities
- `library-browsing`: a new requirement, "Recipe page actions": which actions show as buttons and which sit in the ⋮ menu.

## Impact

- **Code:** `frontend/lib/features/recipes/recipe_view_screen.dart`, the app bar actions only. It reuses the `MenuAnchor` pattern from `book_list_screen.dart`.
- **Tests:**
  - a new widget test for the new requirement;
  - Windows journeys and Android Patrol tests that tap "Imprimir", "Exportar receta" or "Eliminar receta" by tooltip now open the ⋮ menu first: `backup_pdf_search_journeys.dart`, `favorites_journeys.dart`, `item_files_journeys.dart` and `patrol_test/android_test.dart`.
- **No new strings, dependencies or data changes.**
