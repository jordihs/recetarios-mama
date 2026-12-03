# Proposal

## Why

Updating the app on the owner's phone always fails with "App not installed", so every update means uninstalling first, which also deletes the library. Release APKs are signed with Android's development (debug) key. That key differs on every machine, and GitHub's Release workflow most likely gets a new one on each run. Android only installs an update over an app signed with the same key.

## What Changes

- **One signing key for every release APK:**
  - **The key:** a single key file, created once by the owner and kept outside the repository, with a backup.
  - **On this PC:** release builds (`flutter build apk --release`) are signed with it through a local, uncommitted `frontend/android/key.properties` that gives the key's path and passwords. This includes the test APKs built for the owner's phone.
  - **On GitHub:** the Release workflow signs with the same key, taken from encrypted repository secrets.
- **No silent fallback:** a release build without the key fails with a clear message instead of falling back to the debug key.
  - Debug builds, which the emulator tests use, keep the debug key and need nothing.
- **Signature check:** the Release workflow checks that the APK's signing certificate matches the expected fingerprint, which is committed in the repository and is not a secret. A release with a wrong key is never published.
- **Version code:** the build number in `pubspec.yaml` (`1.5.0+1`) goes up with every release, so Android never sees an update as a downgrade.
- **One last uninstall:** the app on the phone is signed with an old key, so it must be uninstalled once more. Export the library first, then import it after installing. From then on, updates install over the app and keep its data.

## Capabilities

### New Capabilities

### Modified Capabilities
- `app-platform`: a new requirement, "Android updates install in place". A new APK, from a GitHub release or a local build, installs over the previous one and keeps the data.

## Impact

- **Gradle:** `frontend/android/app/build.gradle.kts` gets a `release` signing config read from `key.properties` and a check that fails release builds without it. `key.properties`, `*.jks` and `*.keystore` are already git-ignored.
- **The Release workflow** (`.github/workflows/release.yml`):
  1. decodes the key from the `ANDROID_KEYSTORE_BASE64` secret;
  2. writes `key.properties` from the `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD` secrets;
  3. checks the APK's certificate with `apksigner`.
- **New file:** `frontend/android/release-cert-sha256.txt`, the expected certificate fingerprint.
- **README:** how to create the key, set it up on a new machine, add the secrets, back it up, and bump the build number.
- **The owner does by hand:**
  - creates the key (`keytool`, which asks for a password);
  - adds the GitHub secrets, or asks for them to be set with `gh secret set`;
  - keeps a backup of the key and its passwords.
- **No app code or data changes.**
