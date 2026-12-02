# Spec Delta

## ADDED Requirements

### Requirement: Progress while importing a book
While "Importar libro" reads or adds a `.libro` file, a spinner with "Importando libro…" SHALL be shown, which the user cannot dismiss. It SHALL close before the replace-or-keep question and when the import ends, whether it succeeds or fails.

#### Scenario: Progress while importing a book
- **WHEN** the user imports a `.libro` file
- **THEN** a spinner with "Importando libro…" shows while the file is read and while the book is added, and it is gone when the confirmation or error message is shown
