# Spec Delta

## MODIFIED Requirements

### Requirement: Images in content
Users SHALL be able to insert images into content, including into table cells. Consecutive images render as a gallery and an image's alt text renders as its caption.

#### Scenario: Image inside a table cell
- **WHEN** the user taps "Insertar imagen aquí" in a cell of the table dialog, picks an image and accepts the dialog
- **THEN** the image is placed in that cell, not elsewhere in the document

#### Scenario: Same image used twice
- **WHEN** the same image file is inserted twice
- **THEN** it is stored once and both references show it
