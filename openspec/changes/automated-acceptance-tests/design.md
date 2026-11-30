## Context

Test layers today (`flutter test --concurrency=1`, 82 tests):
- **Data-layer unit tests** against an in-memory FFI SQLite (`test/data/`).
- **Widget tests** that render one screen with Riverpod providers overridden by fake data (`test/features/`, `test/widgets/`). They must not touch real sqflite I/O: inside `testWidgets` the FakeAsync zone deadlocks on the FFI isolate.

Gaps: nothing exercises navigation between screens, the real database behind the UI, restarts, file pickers, PDFs or Android. `integration_test/app_test.dart` is stale (written for the removed Python backend) and calls `app.main()`, which opens the **real** user data folder.

The app calls OS services directly: `openFile` / `getSaveLocation` / `getDirectoryPath` (file_selector) in 8 places, `OpenFilex.open` in 2, `getExternalStorageDirectory` for Android export.

## Goals / Non-Goals

**Goals**
- Every scenario in `openspec/specs/` is covered by an automated test, or marked manual-only with a reason (`inventory.md`).
- Integration tests never touch the user's real library.
- Windows integration tests run in CI on every push/PR; an Android smoke suite runs on `main`.
- Future changes keep this up via an OpenSpec rule.

**Non-Goals**
- Pixel/screenshot ("golden") tests. They are brittle across machines and fonts; only reconsider if layout regressions become a real problem.
- Linux CI. Same code path as Windows for everything tested here.
- Testing third-party behavior (the OS file dialog itself, the PDF viewer opening).

## Decisions

### D1. Integration tests with `integration_test` on Windows
Use Flutter's own `integration_test` package (already a dev dependency), run with `flutter test integration_test -d windows`. Real app, real database, real router, real restarts. Alternatives: driving the built app by screenshots (not repeatable, no CI); Patrol for desktop (mobile-focused; not needed for in-app flows).

### D2. Isolated bootstrap
Split `main()` into `main()` → `bootstrap()`. `bootstrap({String? dataDir, List<Override> overrides})` opens `AppDatabase.open(dataDir: …)` and runs the app with extra provider overrides. `main()` keeps current behavior exactly. Integration tests call `bootstrap` with a fresh temp folder per test (or per journey) and the fake platform services. "Restart" = tear down the widget tree, close the database, call `bootstrap` again on the same folder.

### D3. Platform-services seam
One small interface, e.g.:

```dart
abstract class PlatformServices {
  Future<PickedFile?> pickFile(List<XTypeGroup> types);   // bytes + name
  Future<String?> pickSaveLocation(String suggestedName);
  Future<String?> pickDirectory();
  Future<void> openInOs(String path);
  Future<String> androidExportDirectory();
}
```

exposed as `platformServicesProvider` (default implementation = today's calls, unchanged). The 10 call sites read the provider instead. Tests override it with a fake that returns scripted files/paths and records `openInOs` calls. Pickers return bytes, not paths, matching how Android content URIs already have to be handled.

### D4. PDF checks
Generate PDFs in unit tests (real `PdfService`, real in-memory DB, temp output folder) and assert on the output file. The app uses the PDF library's built-in fonts, so with compression turned off text appears literally in the file. Add an optional `compress` flag to `PdfService` (default `true`; tests pass `false`), then assert:
- page count (count page objects) — "every recipe starts on a new page";
- presence/absence of text — section headings, "Introducción" skipped, accented titles.

If literal extraction turns out unreliable for accented text, fall back to rasterizing with pdfium in the integration suite. First task is a short spike to confirm.

### D5. Android smoke suite
A small subset of integration tests (tagged `android`) run on an emulator in CI via `reactivecircus/android-emulator-runner` (Ubuntu, KVM): app boots, restore of `database/biblioteca.recetarios` completes, restored recipes are searchable, a recipe PDF is generated. This guards the Android-specific failures already seen (SQLite temp directory, large transactions). It uses the same fake platform services, so it does **not** cover the real Android document picker (content URIs).

Covering the real picker needs a tool that can tap Android system UI (Patrol, or Maestro). Decision deferred to a spike task: check Patrol's current compatibility with this Flutter version; adopt it only for the two picker scenarios if it works cleanly, otherwise mark them manual-only.

### D6. CI layout
- `frontend` job (existing, Windows): analyze, unit+widget tests.
- `integration-windows` job: `flutter test integration_test -d windows --concurrency=1` on every push/PR. Needs Developer Mode equivalent? (GitHub Windows runners allow plugin symlinks — verify in the first run.)
- `integration-android` job: emulator suite on push to `main` and `workflow_dispatch` (≈10–15 min; too slow for every push).

### D7. Keeping it up
Add to `openspec/config.yaml` → `rules.tasks`: each new or modified scenario gets an automated test task naming the layer (widget / integration / PDF / android), or a "manual-only: <reason>" line. The inventory lives in this change; once archived, test files reference scenario names in their test descriptions (`'favorites: Back from a deep recipe'`) so `grep` maps specs to tests.

## Risks / Trade-offs

- [Integration tests are slow/flaky on CI] → keep journeys few and long rather than many short ones; no fixed sleeps, use `pumpAndSettle` and explicit waits; run with `--concurrency=1`.
- [Seam drifts from real behavior] → default implementation is a thin pass-through with no logic; the Android picker gap is documented, not hidden.
- [FakeAsync + FFI deadlock] → integration tests use `IntegrationTestWidgetsFlutterBinding` with a real event loop, so real DB I/O is allowed there; widget tests keep using fakes.
- [Windows runner symlink restriction] → if `flutter build` needs Developer Mode on the runner, enable it in the workflow step (registry key) or document the limitation.

## Open Questions

- Patrol (or Maestro) for the Android document picker: adopt or mark manual-only? (D5 spike)
- Is literal text extraction from uncompressed PDFs reliable for accented characters? (D4 spike)
