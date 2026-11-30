# Quickstart: Favorites Section

**Feature**: `005-favorites` | **Date**: 2026-08-12

Development setup is unchanged from feature 004 (`frontend/` only, `flutter pub get`, no backend). No new packages are added by this feature.

## Manual smoke (this feature)

1. Open the main page: a "Favorites" card is visible, half the height of a normal book card, showing the app logo. Tap it with zero favorites — Recipes tab (default) and Chapters tab both show an empty state.
2. Open any chapter and any recipe; tap the heart icon on each. Confirm it fills in, and that the same item now shows filled everywhere it appears (its own list card, its detail view).
3. Return to the Favorites card: the newly favorited recipe appears in the Recipes tab (titles-only view by default), the chapter in the Chapters tab.
4. Favorite 3+ recipes; confirm each new one lands at the top of the list, not the bottom.
5. Drag a row by its handle (≡) to reorder the Recipes tab; close and reopen the app; confirm the order persisted. Repeat for the Chapters tab, and confirm the two orders are independent.
6. With enough favorite recipes to require scrolling, scroll down, open one near the bottom, then press back: the Favorites screen must reappear already scrolled to that recipe — no extra scrolling needed to find it again.
7. Open a favorite chapter that has its own subchapters/recipes; from inside it, open one of its own recipes through the normal (non-favorites) listing; press back once → lands on the chapter; press back again → lands on Favorites, scrolled to that chapter.
8. Delete a favorited recipe or chapter from its actual book location; confirm it disappears from the Favorites section with no broken/blank entry.
9. Unfavorite the only item in a tab; confirm that tab shows its empty state again, and the Favorites card is still present on the main page.
10. Confirm no heart icon appears anywhere on a book.

## Test commands

`flutter analyze && flutter test` (frontend) — unchanged. New unit tests for `LocalRepository`'s favorites methods live alongside the existing `test/data/local_repository_test.dart` coverage (add/remove/reorder/insert-at-top/cascade-delete-on-parent-delete).

Run the full suite serialized: `flutter test --concurrency=1`. With default concurrency, parallel test isolates contend on the sqflite FFI global factory and the run can hang (each file passes on its own). Last recorded result: 93/93 green (2026-08-12).

## Validated

Automated: analyzer clean, 93/93 tests green at commit `ca230fc` (v1.4.0). A debug APK was built from that code.

Manual walkthrough of steps 1–10: **not recorded** (T028/T032 still open).
