# Proposal

## Why

Every Android build warns that future Flutter versions will refuse to build the app because four plugins apply the Kotlin Gradle Plugin (KGP) themselves: `device_info_plus`, `file_picker`, `keyboard_height_plugin` and `patrol`. Newer Flutter also requires Gradle 9.3.1 or later, while the project uses 9.1.0. The v1.5.0 release build already broke on this when CI picked up a newer Flutter, and was fixed only by pinning Flutter 3.44.1. This change removes what can be removed with Flutter 3.44.1: the three app plugins that apply KGP, and the old Gradle. A later Flutter upgrade then only has to turn on built-in Kotlin, and is a deliberate change rather than an emergency.

## What Changes

- **Gradle:** the Android Gradle wrapper goes from 9.1.0 to 9.3.1, the minimum the newer Flutter requires.
- **Built-in Kotlin is deferred** (found at apply):
  - **What was planned:** turning on AGP's built-in Kotlin (`android.builtInKotlin=true`), which would have stopped `patrol` from applying KGP.
  - **Why it cannot happen yet:** Flutter 3.44.1's Gradle plugin applies `kotlin-android` to every plugin that does not declare it, whatever that setting says. AGP 9 rejects that when built-in Kotlin is on, so the build fails at the first plugin (`file_selector_android`).
  - **What stays:** the setting stays off for now. `patrol`, a test-only dependency, keeps the warning until the Flutter upgrade turns built-in Kotlin on.
- **The vendored rich-text editor** (`third_party/appflowy_editor`) is where the other three plugins come from; the app does not depend on them directly. The editor uses them only in features the app replaces or never shows, so they are dropped rather than upgraded, and its patch grows:
  - **`keyboard_height_plugin` and `device_info_plus`:**
    - **Their only use:** the editor's mobile-toolbar keyboard observer. The app never shows the mobile toolbar.
    - **Why upgrading is no fix:** `keyboard_height_plugin` 0.3.0, its latest release, still applies KGP unconditionally and has had no release since March 2026.
    - **What replaces them:** the observer becomes a stub that always reports a keyboard height of 0. That is what the app sees today, because the observer is never started.
  - **`file_picker`:**
    - **Its only use:** the editor's own image-upload widget. The app uses its own image block and its own image picker (`PlatformServices.pickFileBytes`) instead.
    - **Why not upgrade:** 13.x removed KGP but rewrote the API (static methods, no `FilePickerResult`, removed parameters).
    - **What replaces it:** the editor's file-picker service keeps its interface with small local types, and its implementation returns "nothing picked". This also drops Apache Tika, which `file_picker` bundles on Android, from the APK.
  - **Docs:** `VENDORED.md` records the larger patch and when it can be removed.
- **Flutter stays pinned at 3.44.1:**
  - **Where:** in CI, the release workflow and locally.
  - **Not in this change:** upgrading Flutter itself. The design records what to check when doing it.
- **No change in what the user sees** on Windows, Linux or Android.

## Capabilities

### New Capabilities

### Modified Capabilities

No spec-level behaviour changes, so the change sets `skip_specs: true`. It covers build tooling and dependencies only. The existing specs, especially `app-platform` (Windows installer and Android APK, same features on both), must keep passing unchanged.

## Impact

- **Android build:**
  - **Gradle wrapper:** `frontend/android/gradle/wrapper/gradle-wrapper.properties`.
- **Dependencies:**
  - **Vendored editor:** `frontend/third_party/appflowy_editor`:
    - its `pubspec.yaml` drops three dependencies;
    - `keyboard_height_observer.dart`;
    - `util/file_picker/file_picker_service.dart` and `file_picker_impl.dart`;
    - one import in `image_upload_widget.dart`;
    - `VENDORED.md`.
  - **Lock file:** `frontend/pubspec.lock`. The app's own `pubspec.yaml` is unchanged.
  - **Plugins left with no user:** `device_info_plus`, `file_picker` and `keyboard_height_plugin` leave the app altogether.
- **Tests:**
  - **No new behaviour tests.** The existing unit, widget, Windows journey and Android Patrol suites are the regression check.
  - **The build check:** the Android build must no longer print the KGP warning.
- **Docs:** the README build section, if the Android build requirements it mentions change.
