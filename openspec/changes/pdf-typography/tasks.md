# Tasks

## 1. Font assets

- [x] 1.1 Add `frontend/assets/fonts/Lora-Regular.ttf` and `Lora-Bold.ttf` (official static builds from the Lora project, v3.021, unmodified; owner approved the download), the OFL licence as `OFL.txt` and a `README.md` recording the source; declare the files under `flutter: assets:` in `pubspec.yaml`; verify `flutter pub get` succeeds, both files report PostScript names `Lora-Regular`/`Lora-Bold`, and they cover Basic Latin, Latin-1 (except the invisible soft hyphen) and • “ ” ‘ ’ … – —

## 2. Tests first

- [x] 2.1 Rewrite `_Pdf.text` in `frontend/test/data/pdf_service_test.dart` to decode Identity-H text through each font's `ToUnicode` CMap (keeping literal-string decoding) and verify the existing PDF tests still pass on the current code
- [x] 2.2 Write the PDF-layer test `pdf-export: Embedded typeface` (recipe and book PDFs reference only embedded Lora fonts, no Helvetica) and verify it fails on the current code
- [x] 2.3 Write the PDF-layer test `pdf-export: Typographic characters` (“ ” ‘ ’ … — present in decoded text, no "Unable to find a font" warning captured) and verify it fails on the current code
- [x] 2.4 Write the PDF-layer test `pdf-export: Bulleted lists` (each ingredient and `- ` list item follows a "•" in decoded text, no warning captured) and verify it fails on the current code

## 3. Implementation

- [x] 3.1 Give `PdfService` an injectable font loader (default `rootBundle.load`; tests read the asset files from disk) and apply Lora Regular/Bold as the document theme in `buildRecipePdf` and `buildBookPdf`; verify `pdf-export: Embedded typeface` and `pdf-export: Typographic characters` pass
- [x] 3.2 Render ingredient lines and markdown `- ` / `* ` items as a row of "•" plus expanded text (hanging indent); verify `pdf-export: Bulleted lists` passes

## 4. Verification and docs

- [x] 4.1 Run `flutter analyze` and `flutter test --concurrency=1` in `frontend/` and verify both are clean (no screen or flow changes, so the Windows integration run is not required)
- [x] 4.2 Add to README.md's Architecture section that PDFs embed the bundled Lora font (`frontend/assets/fonts/`) and verify the paragraph matches the code
- [x] 4.3 Owner prints one recipe and exports one book from the Windows app and confirms Lora is used, bullets show with a hanging indent, and no crossed boxes remain

## Workflow follow-up

- Archive the change once the owner has checked the printed PDFs.
