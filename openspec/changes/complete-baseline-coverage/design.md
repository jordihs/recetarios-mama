## Context

Follow-up to the archived baseline (`2026-11-30-baseline-current-behavior`). The baseline was checked spec→code; this change adds the code→spec direction. The inventory covered every screen and route under `frontend/lib/features`, every dialog, `main.dart` startup, the editor and table dialog, the archive importer, and every key in `frontend/l10n/app_es.arb`.

## Decisions

- Only behavior a user can observe gets a requirement (internal helpers, data classes and route parameters do not).
- Table cells render **top-aligned**. Spec 003 (FR-021) asked for bottom-aligned text in image cells, but the code was later changed to top-align and has a test for it; the spec follows the code.
- Everything else found was already covered by an existing requirement or scenario.

## Additional known gaps

10. **No progress indicator while generating PDFs.** The string "Generando PDF…" exists but is unused; large book exports show nothing until done (spec 002 edge case).
11. **Unused UI strings** left from earlier versions: `connectingBackend`, `backendFailed`, `loading`, `generatingPdf`, `description`, `books`. Harmless; candidates for cleanup.
