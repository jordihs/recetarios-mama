# Proposal

## Why

A book can only be exported to PDF from the "⋮" menu on its card in the book list. Once the owner opens a book, its page has no way to print it, unlike the recipe view, which has a print button in its toolbar. The owner noticed the gap while exporting the books.

## What Changes

- **Print button on the book page:** the book page's toolbar (the screen listing the book's chapters) gets a print button, placed before the edit button, as in the recipe view. Its tooltip is "Exportar libro a PDF".
- **Same export as the menu:** the button runs the existing book export. The PDF is saved in the PDF folder, "PDF guardado en <ruta>" is shown, the file opens, and failures show the error dialog.
- **No double exports:** while the PDF is being generated, the button is disabled and shows a small progress indicator. A large book takes several seconds, and a second tap would otherwise start a second export.
- **Unchanged:** the "Exportar libro a PDF" entry in the book card's menu stays.
- **Chapter pages:** they don't get the button, because there is no chapter-only PDF export.

## Capabilities

### New Capabilities

### Modified Capabilities
- `pdf-export`: new requirement "Export a book from its page" (print button on the book page, same result as the menu entry, disabled while exporting, absent on chapter pages).

## Impact

- **Code:**
  - `frontend/lib/features/chapters/chapter_list_screen.dart`: an export button in the app bar when the screen shows a book (no chapter id).
  - `frontend/lib/features/books/export_book_pdf.dart`: the flow is reused unchanged.
  - No new Spanish strings; the button reuses `exportBookPdf` ("Exportar libro a PDF").
- **Tests:**
  - Widget tests in `frontend/test/features/chapters/chapter_list_test.dart`.
  - A step in the Windows PDF journey in `frontend/integration_test/backup_pdf_search_journeys.dart`.
- **No change to:** data, the PDF layout, or dependencies.
