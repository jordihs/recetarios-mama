# Design

## Context

- **Signing today:** `build.gradle.kts` signs `release` with `signingConfigs.getByName("debug")`.
- **Where the debug key comes from:** it is created per machine, in `~/.android/debug.keystore`. The Release workflow (`ubuntu-latest`) runs on a fresh runner each time, so its debug key most likely differs on every run. That is our inference, not documented behaviour. The APK on the phone came from one of these keys.
- **Git:** `frontend/android/.gitignore` already ignores `key.properties`, `**/*.jks` and `**/*.keystore`.
- **Versioning:** `pubspec.yaml` is at `1.5.0+1`. The `+1` build number becomes Android's `versionCode` and has never been raised. Android accepts an equal version code, but rejects a lower one.

## Goals / Non-Goals

**Goals:**
- All release APKs carry one certificate: local and CI builds, now and later.
- A mismatched APK can't be produced or published by accident.
- The key never enters the repository.

**Non-Goals:**
- Google Play publishing (an upload key and Play App Signing).
- Changing the application id.
- Signing debug builds with the release key.

## Decisions

### 1. The key
- **How it's made:** the owner runs `keytool -genkeypair -v -keystore <path>\recetarios-release.jks -keyalg RSA -keysize 4096 -validity 36500 -alias recetarios`. It prompts for the passwords and the name fields.
- **Where it lives:** outside the repository, e.g. `C:\Users\<user>\keys\recetarios-release.jks`.
- **Why the owner makes it:** the passwords are the owner's to choose, so they are never typed by the assistant or stored in the chat.
- **Validity:** 100 years, so it never expires during the app's life.
- **Backup:** the key file and its passwords go somewhere safe outside the PC. If the key is lost, the next APK needs one more uninstall.

### 2. Gradle signing
- **Reading the key:** `build.gradle.kts` reads `frontend/android/key.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`) if it exists, which is the pattern from the Flutter docs. When it does, it defines `signingConfigs.release` and uses it for the `release` build type.
- **No key:** release gets no signing config, and a check fails every release packaging task (`assembleRelease`, `bundleRelease`, `packageRelease`) at execution time with "Falta la clave de firma de Android: crea frontend/android/key.properties (ver README)". The error is in Spanish to match the project; the build output is otherwise English.
- **Why at execution time:** checking at configuration time would also break debug builds and the emulator tests, which configure the release variant too.

### 3. Release workflow
Before `flutter build apk --release`, a step:
1. decodes `secrets.ANDROID_KEYSTORE_BASE64` into `$RUNNER_TEMP/release.jks`;
2. writes `frontend/android/key.properties` with that path and the three password and alias secrets, using a heredoc with values quoted for `.properties`.

If `ANDROID_KEYSTORE_BASE64` is empty, the step fails with a clear message.

After the build, a step runs `apksigner verify --print-certs` (from the runner's Android SDK build-tools) and compares the SHA-256 certificate digest with `frontend/android/release-cert-sha256.txt`. If they differ, the job fails, so `publish` never runs.

### 4. The expected fingerprint
`release-cert-sha256.txt` holds the certificate's SHA-256 digest, as printed by `keytool -list -v` or `apksigner`. It is public by nature, since anyone can read it from the APK. Committing it pins the key: a future rotation has to be deliberate.

### 5. Version code
- The README release steps say to raise the `+N` build number with every release.
- **This release:** the next version (for example `1.6.0+2`) sets it to 2.
- No automation: releases are rare and manual.

## Risks / Trade-offs

- **Key loss:** the owner must keep the backup. The cost of loss is one more uninstall, which the app's export and import make survivable.
- **Secrets in CI:** they are only readable by workflows of this repository. Pull requests from forks don't get them. This is a single-owner repository.
- **The one-time uninstall:** this is unavoidable, since Android won't accept a new key for an installed app. The README and release notes say to export the library first.
