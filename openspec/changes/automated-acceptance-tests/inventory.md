# Scenario → test inventory

Baseline: 82 tests at commit `37d429e`. One row per scenario in `openspec/specs/`.

**Existing**: **Yes** = a test checks the scenario as stated · **Partial** = only part of it (usually the data layer, or one screen with fake data) · **No** = nothing.
**Target**: U = unit · W = widget · I = integration on Windows · A = Android emulator · P = PDF check · M = manual-only (reason given).

## app-platform

| Scenario | Existing | Target |
|---|---|---|
| No network | No | U (static check: no network packages/permissions in the app) |
| Editor tooltips | Yes (`markdown_editor_test`: toolbar tooltips in Spanish; missed in the first inventory) | — |
| Same library on two devices | Partial (golden restore, desktop only) | A (restore golden archive) |
| Reinstall on Windows | No | U (data-folder resolution per platform/env) |
| Upgrade to the favorites version | No | U (open a v2 database fixture, check content kept and favorites empty) |
| Restore on Android | No | A |
| Change PDF folder | No | I (pick folder via fake, restart, generate PDF, check location) |
| Database cannot be opened | No | W (boot failure screen) |
| Retry after an error | No | W |

## content-editing

| Scenario | Existing | Target |
|---|---|---|
| Content round-trip | Yes (editor round-trip tests) | I (save, reopen screen) |
| Editor opens formatted | Yes | — |
| Source edits sync back | Yes | — |
| Image inside a table cell | Partial (image insertion, not in a cell) | W |
| Same image used twice | No | U (image store) |
| Discard | Yes | — |
| Back with unsaved changes | No | W |
| Add a group | Yes | — |
| Remove cover image | No | I |
| Add a column | No | W (table dialog) |
| Cancel table edit | No | W |
| Unrepresentable content | Partial (real-world content opens formatted) | W |
| Change recipe image | No | I |
| Wide table | No | W |
| GIF cover | No | U (image store format detection) + I |

## favorites

| Scenario | Existing | Target |
|---|---|---|
| Favorite a recipe | Partial (toggle renders state; data layer) | I |
| Unfavorite | Partial | I |
| No heart on books | No | W |
| Empty library | Yes | — |
| Default tab | Yes | — |
| Empty chapters tab | Yes | — |
| New favorite on top | Partial (data layer) | I |
| Drag to reorder | Partial (data layer) | I (drag + restart) |
| Back from a deep recipe | Partial (generic push/pop scroll test) | I |
| Drill down from a favorite chapter | No | I |
| Delete a favorite recipe | Partial (data layer) | I |

## library-backup

| Scenario | Existing | Target |
|---|---|---|
| Export on desktop | Partial (export service) | I (fake save location) |
| Export on Android | No | A |
| Confirmed restore | Partial (service) | I |
| Cancelled restore | No | I |
| Old format | Yes (service) | — |
| Restore clears favorites | No | U |
| Pick from Downloads on Android | No | A + Patrol, or M (real Android document picker; see design D5) |
| Archive from the Python-era app | Yes (golden file) | — |

## library-browsing

| Scenario | Existing | Target |
|---|---|---|
| App start | No | I |
| Empty library | Yes | — |
| Narrow vs wide window | Yes | — |
| Long title | Partial (description truncation) | W |
| Open a chapter | Yes | — |
| Book without chapters | Yes | — |
| Switch to titles only | Yes | — |
| Section order | Yes | — |
| Grouped ingredients | Yes | — |

## library-structure

| Scenario | Existing | Target |
|---|---|---|
| Create a book | Partial (data layer) | I |
| Title is required | Yes | — |
| Add a subchapter | Partial (data layer) | I |
| New recipe opens in edit mode | No | I |
| Delete a chapter | Partial (data layer cascade) | I (incl. favorites and search) |
| Cancel deletion | No | I |
| Reorder books or chapters | Partial (data layer) | I |
| Reorder recipes in a chapter | Partial (data layer) | I (drag) |

## pdf-export

| Scenario | Existing | Target |
|---|---|---|
| Skip images | No | P |
| Cancel | No | I (no file written) |
| Recipes start on new pages | No | P |
| Successful export | No | I (fake `openInOs` records the path) |
| Accented title | No | P |

## recipe-search

| Scenario | Existing | Target |
|---|---|---|
| Match in preparation | Yes | — |
| Accents and case ignored | Partial (case only) | U (accents) |
| Open a result | No | I |
| No matches | Partial (data layer) | W |
| Deleted recipe disappears | Yes | — |

## Summary

70 scenarios: 20 Yes, 19 Partial, 31 No. After this change: 69 automated, 1 conditional (Android document picker: Patrol if the spike succeeds, otherwise manual-only).

## Final state (after implementation)

All 70 scenarios now have an automated test. Tests are named `'<capability>: <scenario>'`, so `grep -r "favorites: Drag to reorder" frontend` finds the test for that scenario.

| Layer | Where | Run with |
|---|---|---|
| Unit | `frontend/test/data/acceptance_unit_test.dart` (+ existing `test/data/*`) | `flutter test --concurrency=1` |
| PDF | `frontend/test/data/pdf_service_test.dart` | same |
| Widget | `frontend/test/widgets/acceptance_widget_test.dart` (+ existing `test/features/*`, `test/widgets/*`) | same |
| Integration (Windows) | `frontend/integration_test/*_journeys.dart`, entry point `app_test.dart` | `flutter test integration_test -d windows` |
| Android (Patrol) | `frontend/patrol_test/android_test.dart` | `patrol test -t patrol_test/android_test.dart` (emulator/device, library file pushed to Downloads) |

Differences from the targets above: "Editor tooltips" was already covered; "GIF cover" is covered at unit level only (format detection and storage), not through the UI; "Image inside a table cell" was reworded in the spec (see the delta) and is tested through the table dialog.
