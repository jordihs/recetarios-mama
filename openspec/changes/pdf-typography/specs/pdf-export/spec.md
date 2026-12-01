# Spec Delta

## ADDED Requirements

### Requirement: Lists render with visible bullets
In PDFs, each ingredient line and each item of a bulleted list in the introduction, preparation or notes SHALL be preceded by a visible bullet mark, with wrapped lines aligned to the item text. PDFs SHALL NOT contain missing-glyph placeholders for list bullets.

#### Scenario: Bulleted lists
- **WHEN** a recipe with ingredients and a bulleted list in its preparation is printed
- **THEN** every ingredient and list item appears with a bullet mark before its text, and no missing-glyph box appears in the PDF

### Requirement: Embedded book typeface
All text in PDFs SHALL use one serif book typeface (regular and bold) embedded in the file, so PDFs look the same in any viewer and can show typographic characters beyond Latin-1, such as bullets, curly quotes, ellipses and dashes.

#### Scenario: Embedded typeface
- **WHEN** a recipe or a book is exported to PDF
- **THEN** all its text uses the embedded typeface and the file relies on no viewer-supplied font

#### Scenario: Typographic characters
- **WHEN** a recipe whose text contains “comillas”, ‘simples’, an ellipsis (…) and a dash (—) is printed
- **THEN** each of those characters appears correctly, with no missing-glyph box
