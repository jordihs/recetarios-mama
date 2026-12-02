# Spec Delta

## MODIFIED Requirements

### Requirement: Large operations work on Android
Bulk operations (library restore, search index rebuild) SHALL complete on Android as on desktop, including a library archive of at least 150 MB with many images: the app SHALL not close or run out of memory while picking or restoring it.

#### Scenario: Restore on Android
- **WHEN** a full library is restored on an Android device
- **THEN** it completes and the restored recipes are searchable

#### Scenario: Restore a large library on Android
- **WHEN** the user restores a `.recetarios` file of about 150 MB, picked through the Android file picker
- **THEN** the app stays open, the restore completes, and all books, recipes and images are restored
