# Design

## Context

`ChapterListScreen` serves two pages:
- **Book page:** `/books/:bookId`, with `chapterId == null`. Its app bar holds only the edit button.
- **Chapter page:** `/books/:bookId/chapters/:chapterId`. Its app bar holds the favourite toggle and the edit button.

The book export is `exportBookPdfFlow(context, ref, bookId)` in `frontend/lib/features/books/export_book_pdf.dart`. It calls `pdfServiceProvider.buildBookPdf`, shows the snackbar, opens the file via `PlatformServices.instance.openInOs` and shows the error dialog. Today only the book card's menu calls it. The recipe view's toolbar order is favourite, print, edit, delete.

## Goals / Non-Goals

**Goals:**
- One-tap book export from the book page, with the same result as the menu.
- No duplicate exports from repeated taps.

**Non-Goals:**
- Exporting a single chapter.
- An options dialog (with or without images) for books; the menu entry has none either.
- Changing the menu entry or the PDF itself.

## Decisions

**A small stateful button widget.** `_ExportBookButton(bookId)` is a `ConsumerStatefulWidget` placed in `ChapterListScreen`'s app bar actions only when `chapterId == null`, before the edit button.
- **While exporting:** it holds a `_busy` flag. While the flag is set, `onPressed` is null and the icon is replaced by a small `CircularProgressIndicator`.
- **Clearing the flag:** the button awaits `exportBookPdfFlow` in a `try/finally` and clears the flag if still mounted. The flow already handles errors itself, so the button re-enables after both success and failure.
- **Why:** the screen stays a plain `ConsumerWidget`. Only the button rebuilds.

**Icon and label.**
- **Icon:** `Icons.print`, the same as the recipe view's print button, so "print" looks the same everywhere. The menu entry keeps its `picture_as_pdf` icon.
- **Tooltip:** reuses the existing `exportBookPdf` string ("Exportar libro a PDF"), which says exactly what happens, so no new l10n entry is needed.
- **Alternative considered:** tooltip "Imprimir". Rejected because the book export has no print dialog and saves a PDF, unlike the recipe's print flow.

**Reuse the flow unchanged.** The menu and the button call the same function, so their saved path, opening and error handling can't drift apart.

## Risks / Trade-offs

- [Leaving the page during an export] → The flow already checks `context.mounted` before showing anything. The PDF still gets saved, and the file still opens.
- [Two export entry points] → Both call one function. The Windows journey covers the button, and the menu keeps its existing coverage.
