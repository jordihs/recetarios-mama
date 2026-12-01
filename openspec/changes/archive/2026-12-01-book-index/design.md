# Design

## Context

**Book page.** `ChapterListScreen` (with `chapterId == null`) renders the book page as a `CustomScrollView`: presentation and note, then the "Capítulos" heading and `_ChapterGrid`.
- **Data:** it comes from two Riverpod families:
  - `chapterListProvider((bookId, parentId))`;
  - `recipeListProvider(chapterId)`, in `recipe_list_section.dart`.
- **Refresh:** every edit flow already invalidates them after creating, renaming, reordering, moving or deleting chapters and recipes.

**Routes.**
- **Chapter:** `/books/:bookId/chapters/:chapterId`.
- **Recipe:** `/books/:bookId/chapters/:chapterId/recipes/:recipeId`.

**Book PDF.** `PdfService.buildBookPdf` adds the pages in this order:
- the cover (`pw.Page`);
- the opening (`_section`, presentation and note);
- then it walks the chapters recursively, adding each chapter section (a `_section` or a centred-title `pw.Page`), its sub-chapters, then its recipes (`_section` each).

There are no footers, page numbers or links.

**What the pdf package (3.13.0) offers.** Three behaviours make the design below possible:
- **Insertion:** `Document.addPage(page, index: i)` lays the page out immediately and inserts its PDF pages at position `i`. `MultiPage` increments the index for each page it creates, so a multi-page section can be inserted in the middle.
- **Page numbers:** `Context.pageNumber` is computed when the file is saved, from the page's final position, so footers added before an insertion still print the right number.
- **Links:** `pw.Anchor(name:)` and `pw.Link(destination:)` create named destinations and links to them, resolved when the file is saved.

## Goals / Non-Goals

**Goals:**
- One definition of "the book's tree in order", shared by the screen and the PDF, so the two indexes can't differ.
- Page numbers in the index that match the actual pages, without laying the book out twice.

**Non-Goals:**
- An index on chapter pages, or a chapter-only index.
- Remembering which levels are expanded across app restarts or after reopening the book.
- Collapsible levels in the printed index (paper can't collapse; the sidebar outline covers that).
- Page numbers in single-recipe PDFs.
- Search inside the index.

## Decisions

**The book tree.** `BookIndexEntry` holds `kind` (chapter or recipe), `id`, `chapterId` (a recipe's chapter, used for its route), `title` and `depth` (0 for top-level chapters).
- **Screen (revised during apply):** the index widget builds the flat, ordered list itself, through the shared walk below. It `ref.watch`es `chapterListProvider(...)` level by level and `recipeListProvider(chapterId)` for each chapter, and lists still loading count as empty until they arrive.
- **Why no provider:** the plan was a `bookIndexProvider` built on those providers. On Windows it threw "setState() called during build" when returning to the book page. Riverpod resumes paused providers while the page rebuilds, and a provider that depends on them then schedules its own refresh mid-build. Widgets watching the lists directly, as the existing screens do, don't have that problem.
- **Depth:** a recipe's depth is its chapter's depth + 1.
- **Refresh:** because the widget watches the very providers the edit flows already invalidate, the index refreshes after any change without new invalidation calls.
- **Alternative considered:** a single SQL query over the whole tree. Rejected, because it would need its own invalidation in every edit flow, and the per-level queries are cheap for a single-user local database.

**Screen rendering.**
- **Placement:** between the introduction block and the "Capítulos" heading, a `SliverToBoxAdapter` holds:
  - the heading "Índice" (`titleMedium`, the same as "Capítulos");
  - one row per entry, in the same 860-wide centred column as the presentation.
- **Rows:** each row is an `InkWell` with left padding `16 + 20 × depth`. Chapters print in `titleSmall` (bold) and recipes in `bodyMedium`, with a small leading icon (`menu_book` for chapters, `restaurant` for recipes) so levels can be told apart at a glance.
- **Navigation:** tapping a title calls `context.push` to the chapter or recipe route, so back returns to the book page.
- **Hidden when empty:** the section is omitted when the list is empty. Loading and error states show nothing (the cards below already show their own).

**Collapsing on screen.**
- **Widget:** the index section is a small `StatefulWidget`, `_BookIndex`, holding a `Set<String>` of expanded chapter ids, empty at first.
- **What shows:** it walks the flat entry list and shows an entry only if every chapter above it is expanded. It works out each entry's ancestors from depths as it goes: a stack of the chapter ids above it.
- **Expand control:**
  - **Which chapters:** a chapter entry whose next entry is deeper has contents.
  - **Control:** those chapters get a trailing `IconButton` (`expand_more` / `expand_less`), with the tooltip "Desplegar" / "Plegar".
  - **Behaviour:** it toggles the chapter's id without navigating. Chapters without contents get no button.
- **Collapsing a parent:** this hides everything under it. The expanded ids of its descendants stay in the set, so re-expanding the parent restores the sub-levels as they were. This is the usual tree-view behaviour.
- **Lifetime:** the state lives in the widget, so it survives pushing a chapter or recipe on top of the book page, which stays mounted, and it resets when the book page is opened again.
- **Changed contents:** when the contents change, ids that no longer exist are simply ignored.
- **Alternative considered:** `ExpansionTile`. Rejected because its header tap toggles instead of navigating, and nesting tiles for three or more levels gives uneven indentation.

**Sidebar outline in the PDF (revised during apply).**
- **Targets:** each chapter's and recipe's title is wrapped in `pw.Anchor(name: 'e<i>')`, and the index heading in `pw.Anchor(name: 'indice')`. These named destinations are the targets of both the index links and the bookmarks.
- **Building the outline:** once every page, including the inserted index, is in place, the export builds the outline itself from the index entries. It adds "Índice" first, then each entry as a `PdfOutline(title:, anchor: 'e<i>')`, nested under the last chapter of the level above.
- **Why not outline widgets:** the plan was `pw.Outline` widgets, but they create their bookmarks in layout order, not page order. Multi-page sections lay out when added, while single title pages lay out when the file is saved. That nested recipes under the wrong parent and put "Índice" last. Building the tree from the entries makes the order independent of layout.
- **Collapsed by default:** the pdf package writes `/Count` as negative for every outline item with children (closed). Only the outline root's count is positive, so viewers show the top level with chapters closed. That is exactly the required default, with no extra code.

**One tree-walk for both.** `PdfService` can't use Riverpod, so the order lives in one plain synchronous function in `frontend/lib/data/book_index.dart`: `walkBookIndex({chaptersOf, recipesOf})`. It takes the two lookups as parameters.
- **Screen:** the widget passes the watched providers' current values.
- **PDF:** `PdfService` calls `buildBookIndex`, which loads the book's chapter and recipe lists from the repository and then runs the same walk. It lays out chapters and recipes in the order the walk returns.
- **Tests:** a unit test covers the walk's order and depths once, for both callers.

**PDF: index pages and page numbers without a second pass.**
1. Add the cover and the opening as today, and remember `openingEnd`, the number of pages so far.
2. Lay out the chapters and recipes in index order. Before adding each section, record `start = pages so far` (0-based, before the index exists). Wrap the section's title in `pw.Anchor(name: 'e<i>')`, the target of both its index link and its sidebar bookmark (below).
3. **Count the index pages:** build the index `MultiPage` once into a throwaway document with the same theme, using the final entries and page numbers plus a guessed offset (`k = 1`), and read how many pages it produced. If that count differs from `k`, rebuild with the new count; this settles in one or two rounds, because the numbers' widths hardly change the layout.
4. **Insert the index:** `pdf.addPage(indexSection, index: openingEnd)`. Each entry shows `start + k + 1` as its page number and links to `e<i>`.
- **Entry layout (revised at the owner check):** title, a dot leader filling the line, and the page number right-aligned at the margin.
  - **Wrapping:** the export breaks the title into lines itself, measured with Lora Bold's glyph widths (the widest face, as for table columns). The width allowed is the line minus the indentation, the number and a minimum 24 pt leader.
  - **Last line:** a row of the title's last line, an expanding dotted rule, and the number. The dots therefore always run from the end of the text to the number.
  - **Number weight:** page numbers are always regular weight, even next to a bold chapter title. Mixed weights in the number column looked inconsistent at the owner check.
  - **Why:** two earlier attempts failed at the owner check. A flexible title with a spacer left the numbers at varying positions. A full-width dotted rule masked by white boxes behind the text hid the dots of wrapped titles, because a wrapped title's box spans the full width. The left indent is 14 pt per depth; chapters print bold and recipes regular.
- **Long titles:** a title longer than the line wraps within its column, with the number on the last line.

**Footers.**
- **Book sections:** book-PDF sections (`_section` and the centred chapter title pages) get a footer with `context.pageNumber`, centred, 9 pt, grey.
- **Cover:** the cover `pw.Page` gets none.
- **Recipe PDFs:** they keep footer-less sections, via a `numbered` flag on `_section`.
- **Correct after insertion:** footers render when the file is saved, so pages after the inserted index print their final numbers.

**Strings.** "Índice" (`bookIndex`), "Desplegar" (`expand`) and "Plegar" (`collapse`) are added to the Spanish ARB. The PDF uses the same literal, as "Notas" already does.

## Risks / Trade-offs

- [The index page count changes between counting and inserting] → It's the same widgets with the same numbers, so it can't. As a final guard, the export asserts that the document grew by exactly `k` pages.
- [A very large book means a large index on screen] → It starts collapsed to the top-level chapters, and even fully expanded it's a plain column of a few hundred rows at most, which is cheap.
- [Viewers that ignore the closed flag show the outline expanded] → That's acceptable. Acrobat, Edge, Chrome and SumatraPDF honour it.
- [Existing book-PDF tests read titles in page order, and the index now lists those titles first] → They switch to the text after the index pages. This is a test task.
- [Footer text adds digits to every page's text] → Test helpers that compare whole-page text use `contains`, which is unaffected. The blank-page check still works, since a page with only a number counts as having text. The `No blank pages` test is tightened to ignore a lone page-number run.
- [Anchor names must be unique] → They use the entry's index position (`e<i>`), not titles.
