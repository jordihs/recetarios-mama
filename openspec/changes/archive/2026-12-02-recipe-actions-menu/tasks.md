# Tasks

## 1. Tests first

- [x] 1.1 Widget tests in `frontend/test/features/recipes/recipe_view_test.dart`. Verify they fail before 2.1:
  - `library-browsing: Actions on the recipe page`: favorite toggle, "Editar" and the menu tooltip are present; no "Imprimir", "Exportar receta" or "Eliminar receta" tooltips;
  - `library-browsing: Actions from the menu`: opening the menu lists the three items, and choosing "Eliminar receta" shows the existing delete confirmation;
  - `library-browsing: Longer title on a phone`: at a 360×800 surface, the title has room for at least "Tortilla de": its rendered width is at least the width of that text in the title style (measured with a `TextPainter`).
  - Also check that while editing, the bar shows no ⋮ menu.

## 2. Recipe page

- [x] 2.1 In `recipe_view_screen.dart`, keep `FavoriteToggle` and the "Editar" button, and replace the print, export and delete `IconButton`s with a `MenuAnchor` of `MenuItemButton`s that call the same flows (design: Decision 2). Verify the 1.1 tests pass.

## 3. Existing tests

- [x] 3.1 Open the ⋮ menu first with the harness's existing `openAppBarMenu()`, which finds the ⋮ button in any app bar, and update the taps:
  - `backup_pdf_search_journeys.dart`, "Imprimir";
  - `favorites_journeys.dart`, "Eliminar receta";
  - `item_files_journeys.dart`, "Exportar receta";
  - `patrol_test/android_test.dart`, "Imprimir" and the "Exportar receta" `_startExport`.

  Verify the Windows journeys pass unchanged in what they assert. The Patrol edits are checked by analyze only; run them only if the owner asks.

## 4. Docs and verification

- [x] 4.1 README: no architecture or build change, so nothing to update. Confirm and tick.
- [x] 4.2 Run in `frontend/`, and verify all pass:
  - `flutter analyze`;
  - `flutter test --concurrency=1`;
  - `flutter test integration_test -d windows`.
- [x] 4.3 Owner check on the phone: the recipe title shows much more, and print, export and delete work from the ⋮ menu.

## Workflow follow-up

- Archive the change once the owner has checked it.
