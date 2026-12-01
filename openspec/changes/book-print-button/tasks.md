# Tasks

## 1. Tests first

- [x] 1.1 In `frontend/test/features/chapters/chapter_list_test.dart`, write the widget tests below, overriding `pdfServiceProvider` with a fake whose `buildBookPdf` is driven by a `Completer` and replacing `PlatformServices.instance` with a fake that records opened paths (reset in `tearDown`). Verify each fails on the current code.
  - `pdf-export: Export from the book page`: the snackbar shows "PDF guardado en", and the fake records the opened path.
  - `pdf-export: Export in progress`: the button is disabled while the completer is pending, a second tap makes no second `buildBookPdf` call, and the button is enabled after completion.
  - `pdf-export: Export fails from the book page`: the error dialog appears and the button is enabled again.
  - `pdf-export: No print button on chapter pages`: `ChapterListScreen` with a `chapterId` has no "Exportar libro a PDF" tooltip.

## 2. Button on the book page

- [x] 2.1 Add `_ExportBookButton` (a `ConsumerStatefulWidget` with a busy flag, `Icons.print`, tooltip `l10n.exportBookPdf`, and a progress indicator while busy) and place it in `ChapterListScreen`'s app bar before the edit button, only when `chapterId == null`. It calls `exportBookPdfFlow` in `try/finally`. Verify the four tests from 1.1 and the existing chapter-list tests pass.
- [x] 2.2 Extend the Windows journey `app-platform: Change PDF folder / pdf-export: Cancel, Successful export` in `frontend/integration_test/backup_pdf_search_journeys.dart`: after the menu export, open the book, tap its print button, and check that the book PDF is saved and opened again. Rename the test to include `pdf-export: Export from the book page`, and verify it passes on Windows.

## 3. Verification

- [x] 3.1 Run `flutter analyze`, `flutter test --concurrency=1` and `flutter test integration_test -d windows` in `frontend/` (`PATROL_ANALYTICS_ENABLED=false`), and verify all pass. README needs no update: no build, release or architecture change.
- [x] 3.2 Owner check: open each book in the Windows app, export it with the new button, and confirm the PDF opens and the button is disabled while the export runs.

## Workflow follow-up

- Archive the change once the owner has checked it.
