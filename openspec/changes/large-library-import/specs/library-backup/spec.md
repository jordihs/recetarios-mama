# Spec Delta

## MODIFIED Requirements

### Requirement: Restore replaces the whole library
"Importar biblioteca" SHALL warn that the entire current library will be replaced and proceed only on confirmation. A successful restore SHALL make books, chapters, recipes, order and images equivalent to the exported ones and rebuild search. While it runs, a spinner with "Importando biblioteca…" SHALL be shown, which the user cannot dismiss, until it succeeds or fails.

#### Scenario: Confirmed restore
- **WHEN** the user picks a `.recetarios` file and confirms
- **THEN** the previous library is gone and the restored one is shown

#### Scenario: Cancelled restore
- **WHEN** the user cancels the confirmation
- **THEN** the existing library is untouched

#### Scenario: Progress while restoring
- **WHEN** the user confirms a restore
- **THEN** a spinner with "Importando biblioteca…" shows until the restore ends, and then it closes and the result message is shown (success or error)
