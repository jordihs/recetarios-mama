# Spec Delta

## ADDED Requirements

### Requirement: Startup feedback
While the app opens its database it SHALL show "Iniciando la aplicación…". If the database cannot be opened it SHALL show "No se ha podido abrir la base de datos." with the error, instead of a blank or crashing screen.

#### Scenario: Database cannot be opened
- **WHEN** the data folder is not writable at startup
- **THEN** the app shows the database error message

### Requirement: Retry when the library fails to load
If loading the book list fails, the home screen SHALL show the error and a "Reintentar" button that tries again.

#### Scenario: Retry after an error
- **WHEN** the book list fails to load and the user taps "Reintentar"
- **THEN** the app loads the book list again
