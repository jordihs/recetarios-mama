# Tasks

## 1. The key (owner)

- [x] 1.1 The owner creates the key with the `keytool` command from design.md (Decision 1), outside the repository, and backs up the file and passwords.
- [x] 1.2 The owner writes `frontend/android/key.properties` (git-ignored), with `storeFile` set to the key's path, plus `storePassword`, `keyAlias` and `keyPassword`. Check that `git status` doesn't show it.
- [x] 1.3 Record the certificate's SHA-256 digest in `frontend/android/release-cert-sha256.txt`. Read it with `keytool -list -v -keystore <path> -alias recetarios`; this asks for the store password, so the owner runs it, or run `apksigner` on a signed APK after 2.1.

## 2. Gradle signing

- [x] 2.1 In `frontend/android/app/build.gradle.kts`, add the `release` signing config from `key.properties` and the execution-time check (design: Decision 2). Remove the debug-signing comment.
- [x] 2.2 manual-only (`app-platform: Release without the key`): it needs the key file moved aside, which the test suite can't do safely.
  - Temporarily rename `key.properties` and run `flutter build apk --release`: it fails with the Spanish message and leaves no new `app-release.apk`.
  - Restore the file, and `flutter build apk --debug` still builds without the key.
- [x] 2.3 Build `flutter build apk --release` with the key, and check with `apksigner verify --print-certs` that its SHA-256 matches `release-cert-sha256.txt`.

## 3. Release workflow

- [x] 3.1 In `.github/workflows/release.yml`, add the steps that decode the key and write `key.properties` before the build, and the `apksigner` fingerprint check after it (design: Decision 3). Fail clearly if the secret is missing.
- [x] 3.2 The owner adds the four secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) in the repository settings, or asks for `gh secret set` to be run. The base64 is made with `[Convert]::ToBase64String([IO.File]::ReadAllBytes('<path>'))`.

## 4. Version and docs

- [x] 4.1 README:
  - replace "Release APKs are currently signed with the debug key" with the signing setup: create the key, `key.properties`, the GitHub secrets, backup, and what happens if the key is lost;
  - add "raise the `+N` build number for every release" to the release steps;
  - note the one-time uninstall: export the library first.
- [x] 4.2 Run `flutter analyze` and `flutter test --concurrency=1` in `frontend/`. No screens change, so no Windows journeys are needed.

## 5. Owner check

- [x] 5.1 manual-only (`app-platform: Local test APK over a release`, `app-platform: Update from a GitHub release`): needs the owner's phone.
  1. Export the library, uninstall the old app once, install the newly signed local APK, and import the library.
  2. Install a second locally built APK over it, with a raised build number: it updates without uninstalling and the library is kept.
  3. After the next GitHub release, its APK also installs as an update.

## Workflow follow-up

- Archive the change once the owner has checked it.
