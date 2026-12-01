# Spec Delta

## ADDED Requirements

### Requirement: Tables in PDFs
Tables in recipe, chapter and book text SHALL print in PDFs as bordered grids, never as raw markdown. Cells SHALL show their text, including line breaks, and their images scaled to the column with captions below. A non-empty header row SHALL print in bold; an all-empty one SHALL be omitted. Tables longer than a page SHALL continue on the next page between rows. With images excluded, image cells SHALL show only their captions.

#### Scenario: Text table
- **WHEN** a recipe whose preparation contains a table with a header row and two body rows, one cell holding a line break, is printed
- **THEN** the PDF shows the header and cell texts in table order, the two lines of the broken cell as separate lines, and no markdown symbols such as "|" or "---"

#### Scenario: Empty header row
- **WHEN** a table whose header cells are all empty is printed
- **THEN** the PDF shows only its body rows, with no empty first row

#### Scenario: Photo grid
- **WHEN** a chapter introduction holding a table of three columns, each cell with a captioned image, is exported in a book
- **THEN** all three images appear side by side on one row, each with its caption

#### Scenario: Photo grid without images
- **WHEN** a recipe whose introduction holds a table of captioned images is printed with "Incluir imágenes" unticked
- **THEN** the PDF contains no images and shows each caption in its cell

#### Scenario: Long table spans pages
- **WHEN** a table with more rows than fit on one page is printed
- **THEN** the PDF is generated, the table continues on the next page, and every row appears once

#### Scenario: Wide table
- **WHEN** a table with 11 columns of single words is printed
- **THEN** all 11 columns fit within the page width and every word appears

### Requirement: Bold and italic text
Bold, italic and bold italic text SHALL print in the bold, italic and bold italic styles of the embedded typeface wherever rich text prints (paragraphs, list items, headings and table cells), and their markdown markers SHALL NOT appear in the PDF.

#### Scenario: Bold and italic in a paragraph
- **WHEN** a recipe whose preparation contains "**Pasos para preparar**", "*al dente*" and "***muy caliente***" is printed
- **THEN** each phrase prints in bold, italic and bold italic respectively, embedded in the file, and no "*" or "_" markers appear

#### Scenario: Bold in list items and table cells
- **WHEN** a bulleted list item and a table cell containing bold text are printed
- **THEN** the bold text prints in the bold style without markers

### Requirement: No blank pages
PDFs SHALL NOT contain blank pages: every page SHALL show text or an image.

#### Scenario: No blank pages
- **WHEN** recipes whose content ends at many different heights, including right at the bottom margin, are printed alone and as a book
- **THEN** no page of the PDFs is blank

### Requirement: Editor formatting in PDFs
Every formatting the content editor offers (bold, italic, section title, subtitle, bulleted list, table and image) SHALL print formatted in PDFs, so that no content written with the editor prints as markdown syntax.

#### Scenario: Content using every editor format
- **WHEN** a chapter introduction using a section title, a subtitle, bold, italic, a bulleted list, a table and an image is exported in a book
- **THEN** the PDF shows all of it formatted and contains none of the markdown markers "##", "**", "|", "---" or "![" 
