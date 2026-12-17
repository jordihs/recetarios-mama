# Tasks

## 1. Tests first

- [x] 1.1 Widget tests in `frontend/test/features/recipes/recipe_view_test.dart`, using the existing `_app` helper with two recipes. Verify that the phone test fails before 2.1:
  - `library-browsing: Header on a phone`: on a 360×800 surface, no overflow error is reported (`tester.takeException()` is null), and "Recetas", "Añadir receta", the `Switch` and "Solo títulos" are all found, each fully inside the surface width.
  - `library-browsing: Header on a wide screen`: on a 1280×800 surface, "Recetas" and the `Switch` are on the same line (their vertical centres are equal).

## 2. Fix

- [x] 2.1 In `recipe_list_section.dart`, replace the header `Row` with the `Wrap` of two groups (design: Decision 1). Verify the 1.1 tests pass, and the existing "toggle switches between detailed and titles-only modes" test still passes.

## 3. Docs and verification

- [x] 3.1 README: no build, release or architecture change, so nothing to update. Confirm and tick.
- [x] 3.2 Run in `frontend/`, and verify all pass:
  - `flutter analyze`;
  - `flutter test --concurrency=1`;
  - `flutter test integration_test -d windows`, because a screen changes.
- [x] 3.3 Android/Patrol: `book-recipe-exchange: Export a recipe on Android` is checked by the CI run after the commit is pushed, not on the local emulator. manual-only: confirm that CI job passes once the owner asks to push. Passed in CI run 50131478922 (2026-12-17).
