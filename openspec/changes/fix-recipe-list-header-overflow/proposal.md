# Proposal

## Why

In a chapter, the header of the recipe list ("Recetas", the add-recipe button, the "Solo títulos" switch and its label) is one fixed row. On a narrow phone it is 63 pixels too wide, so its end is cut off. The Android test "Export a recipe on Android" fails in CI because of this overflow, in every run since at least 2026-12-03.

## What Changes

- The recipe-list header wraps: when everything doesn't fit on one line, the switch and its label move to a second line instead of overflowing.
- On wide screens nothing changes: the header stays on one line, with the switch on the right.

## Capabilities

### New Capabilities

### Modified Capabilities
- `library-browsing`: "Recipe list modes" gains a scenario saying the list header fits a phone-width screen without overflowing.

## Impact

- `frontend/lib/features/recipes/recipe_list_section.dart`: the header row.
- `frontend/test/features/recipes/recipe_view_test.dart`: new widget tests for narrow and wide widths.
- No data, platform or dependency changes.
