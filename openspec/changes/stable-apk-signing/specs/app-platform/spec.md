# Spec Delta

## ADDED Requirements

### Requirement: Android updates install in place
Every release APK, whether published on GitHub or built locally for testing, SHALL be signed with the same app key and carry a version code not lower than the previous release's, so it installs over an installed copy without uninstalling and keeps the library. A release build or release workflow without that key SHALL fail rather than produce an APK signed with another key.

#### Scenario: Update from a GitHub release
- **WHEN** the owner installs the APK of a new GitHub release over the previous one on the phone
- **THEN** Android updates the app without asking to uninstall, and the library is still there

#### Scenario: Local test APK over a release
- **WHEN** the owner installs a locally built release APK over the version installed from GitHub
- **THEN** it installs as an update and the library is kept

#### Scenario: Release without the key
- **WHEN** a release APK is built without the signing key configured
- **THEN** the build fails with a message saying the key is missing, and no APK is produced
