# Tasks

## 1. Baseline

- [x] 1.1 Record the baseline with Flutter 3.44.1 in `frontend/`:
  - run `flutter build apk --release` and save the KGP warning line, which lists the four plugins;
  - note the APK size;
  - check that `flutter pub deps --style=list` lists `device_info_plus`, `file_picker` and `keyboard_height_plugin` only under `appflowy_editor`.

## 2. Vendored editor drops the three plugins

- [x] 2.1 Replace `third_party/appflowy_editor/lib/src/editor/toolbar/mobile/utils/keyboard_height_observer.dart` with a plugin-free stub. It keeps the same public members: `instance`, `currentKeyboardHeight` (always 0), `androidSDKVersion`, `addListener`, `removeListener`, `dispose` and `notify`.
- [x] 2.2 In `util/file_picker/file_picker_service.dart`, define local `FileType`, `FilePickerStatus` and `PlatformFile` (`name`, `path`, `bytes`) in place of the `file_picker` import. In `file_picker_impl.dart`, make `pickFiles`, `getDirectoryPath` and `saveFile` return `null`. In `image_upload_widget.dart`, drop the `file_picker` import and use the local `FileType`.
- [x] 2.3 Remove `device_info_plus`, `file_picker` and `keyboard_height_plugin` from `third_party/appflowy_editor/pubspec.yaml`. Run `flutter pub get` and check that none of the three is left in `pubspec.lock` or in `flutter pub deps`.
- [x] 2.4 Update `third_party/appflowy_editor/VENDORED.md`:
  - list the new local deltas (the stub observer, the local file-picker types and no-op picker, the removed dependencies);
  - say why each is safe (the app never builds the mobile toolbar, and replaces the image block and its picker);
  - say what to revisit if the app starts using those editor features.

## 3. Android build: Gradle (built-in Kotlin deferred)

- [x] 3.1 Try turning on built-in Kotlin in `frontend/android/`, and revert it when Flutter 3.44.1 rejects it:
  - **Tried:** set `android.builtInKotlin=true` and removed the `org.jetbrains.kotlin.android` entry from `settings.gradle.kts`.
  - **Result:** the release build failed. Flutter 3.44.1's Gradle plugin applies `kotlin-android` to `file_selector_android`, and AGP 9 rejects it when built-in Kotlin is on.
  - **Reverted:** `gradle.properties`, `settings.gradle.kts` and `app/build.gradle.kts` are back as they were (design: Decision 1).
- [x] 3.2 Update the Gradle wrapper `distributionUrl` from 9.1.0 to 9.3.1 (and its checksum, if one is set). Bump AGP within 9.x only if the build rejects 9.0.1.
- [x] 3.3 Run `flutter build apk --release` with Flutter 3.44.1 (set `JAVA_TOOL_OPTIONS` for the loopback workaround and run `android\gradlew --stop` first). Verify:
  - the build succeeds;
  - the KGP warning lists only `patrol`;
  - the APK size compared with the baseline from 1.1.

## 4. Docs and verification

- [x] 4.1 Update the README build section:
  - Android builds use Gradle 9.3.1;
  - built-in Kotlin stays off until the Flutter upgrade (Flutter 3.44.1 cannot build with it on);
  - Flutter stays pinned at 3.44.1 in CI and in the release workflow until it is deliberately upgraded.
- [x] 4.2 Run in `frontend/` (with `PATROL_ANALYTICS_ENABLED=false`), and verify all pass:
  - `flutter analyze`;
  - `flutter test --concurrency=1`;
  - `flutter test integration_test -d windows`.
- [x] 4.3 Run the Android Patrol suite on the API 34 emulator (`patrol test -t patrol_test/android_test.dart --device emulator-5554`, with the Downloads fixtures pushed), and verify all 4 tests pass. Re-run once if the test orchestrator drops a test ("Expected 4 tests, received 3"; see the CI retry).
- [x] 4.4 Owner check on Android, with the release APK installed on the emulator or a phone:
  - open a recipe in the editor;
  - type with the on-screen keyboard;
  - insert an image from the toolbar;
  - import a `.receta` file through the Android file picker.

## Workflow follow-up

- Push the branch to `main`. CI runs the Android job with the new build.
- Archive the change once the owner has checked it.
- Later, as its own change (at a major Flutter release): upgrade Flutter beyond 3.44.1, turn on built-in Kotlin (`android.builtInKotlin=true`, drop the `org.jetbrains.kotlin.android` entry) and revisit `android.newDsl`.
