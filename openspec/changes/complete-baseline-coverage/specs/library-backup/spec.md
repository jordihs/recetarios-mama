# Spec Delta

## ADDED Requirements

### Requirement: Restore archives from older app versions
Restoring SHALL accept format-2 archives written by earlier versions of the app, including ones without item ids, with subchapters under a `children` key, with ingredients stored in the old text form, or with the literal text "None" for a missing image. Items without ids get new ones; unreadable ingredients become an empty list; "None" images are treated as no image.

#### Scenario: Archive from the Python-era app
- **WHEN** the user restores a `.recetarios` file exported by the pre-1.3 app
- **THEN** all its books, chapters, recipes and images are restored
