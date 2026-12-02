# Design

## Context

See proposal.md (Why) for the motivation. The current state, as observed:

- **Android build files:**
  - `gradle.properties` sets `android.builtInKotlin=false` and `android.newDsl=false`. Both were added by the Flutter template.
  - `settings.gradle.kts` declares AGP 9.0.1 and `org.jetbrains.kotlin.android` 2.3.20 (`apply false`).
  - `app/build.gradle.kts` applies only `com.android.application` and the Flutter plugin, then sets `kotlin { compilerOptions { jvmTarget = JVM_17 } }`.
  - The Gradle wrapper is 9.1.0.
- **Who brings in the three plugins:** only the vendored `appflowy_editor` 6.2.0 depends on `device_info_plus` (^11), `file_picker` (^10.2) and `keyboard_height_plugin` (^0.1.5). The app depends on none of them directly.
- **What the app uses of those editor features:** none.
  - `keyboard_height_plugin` and `device_info_plus` are used only by `KeyboardHeightObserver`. Its singleton is created only by `MobileToolbarV2`, which the app does not use. `scroll_service_widget.dart` reads only the static `currentKeyboardHeight`, which therefore stays 0 today.
  - `file_picker` is used only by the editor's `ImageUploadWidget`, through `FilePickerService` and `FilePicker`. The app replaces the image block with `_LocalImageBlockComponentBuilder` and inserts images through `PlatformServices.pickFileBytes`.
- **How each plugin handles KGP:**
  - `patrol` 4.12.0 (latest) skips KGP when the host sets `android.builtInKotlin=true` on AGP 9 or later.
  - `device_info_plus` does the same from 13.2/13.3.
  - `file_picker` dropped KGP in 12.x/13.x, together with a breaking API rewrite.
  - `keyboard_height_plugin` 0.3.0 (latest) applies `kotlin-android` unconditionally.

## Goals / Non-Goals

**Goals:**
- `flutter build apk` with Flutter 3.44.1 warns about `patrol` only (no app plugin applies KGP).
- The Gradle wrapper meets the newer Flutter minimum, 9.3.1.
- Every existing test suite passes unchanged, and the app behaves the same on all platforms.

**Non-Goals:**
- **Upgrading Flutter.** It stays pinned at 3.44.1 in CI, the release workflow and locally.
- **`android.newDsl=false`.** It is untouched unless the build requires otherwise; it is a separate migration.
- **AGP.** It stays at 9.0.1 unless Gradle 9.3.1 forces a bump.
- **Un-vendoring `appflowy_editor`.** The removal condition is unchanged.
- **iOS/macOS**, which are not targets.

## Decisions

1. **Keep `android.builtInKotlin=false` for now; turn it on with the Flutter upgrade.** (Revised at apply.)
   - **What was planned:** turning on built-in Kotlin, which would fix `patrol` with no version change.
   - **What happened when tried:**
     - **The cause:** Flutter 3.44.1's Gradle plugin (`FlutterPluginUtils.detectApplyingKotlinGradlePlugin`) calls `pluginManager.apply("kotlin-android")` on every Android subproject whose build file does not declare KGP, regardless of `android.builtInKotlin`.
     - **The failure:** with built-in Kotlin on, AGP 9 rejects that, and the build fails at `file_selector_android` ("The 'org.jetbrains.kotlin.android' plugin is no longer required…").
   - **So:** the setting, the `org.jetbrains.kotlin.android` entry in `settings.gradle.kts` and the app's `kotlin {}` block stay as they are.
   - **What is left:** only `patrol` keeps the KGP warning. It is a test-only dependency and is not shipped in the app.
   - **Alternative:** patch Flutter's Gradle plugin. Rejected: never patch the SDK.

2. **Drop `keyboard_height_plugin` and `device_info_plus` from the vendored editor, with a stub observer.**
   - **What the stub keeps:** `KeyboardHeightObserver`'s public surface (`instance`, `currentKeyboardHeight`, `androidSDKVersion`, `addListener`, `removeListener`, `dispose`, `notify`). It no longer touches any plugin, so the height stays 0 and listeners are never called by a platform event.
   - **Why it is safe:** this is exactly the app's current runtime behaviour.
   - **Alternative:** upgrade `keyboard_height_plugin`. Rejected: no release removes KGP.
   - **Alternative:** fork the plugin. Rejected: more vendored code for a feature the app does not use.

3. **Drop `file_picker` from the vendored editor, with local types.**
   - **What changes:** `file_picker_service.dart` defines minimal `FileType`, `FilePickerStatus` and `PlatformFile` (`name`, `path`, `bytes`) in place of the package imports. `FilePicker` (the implementation) returns `null` from `pickFiles`, `getDirectoryPath` and `saveFile`. `image_upload_widget.dart` uses the local `FileType`.
   - **What stays the same:** the service's public shape, so editor code that references it still compiles.
   - **Alternative:** upgrade to `file_picker` 13 and adapt the service to its static API. Rejected: it is a larger patch to dead code, and it keeps Apache Tika in the APK.

4. **Gradle wrapper from 9.1.0 to 9.3.1** (update `distributionUrl`, and its checksum if one is set). AGP is bumped within 9.x only if Gradle 9.3.1 rejects 9.0.1.

5. **Verification is by the existing suites plus the build output.** There is no new behaviour, so no new behaviour tests. Instead:
   - grep the `flutter build apk` output for the KGP warning;
   - check that the resolved package list no longer contains the three plugins;
   - run the Android Patrol suite, which exercises the patrol plugin, the document picker and the export paths.

## Risks / Trade-offs

- **Built-in Kotlin cannot be turned on with Flutter 3.44.1.** This risk happened: see Decision 1.
  - **Consequence:** the KGP warning drops from four plugins to `patrol` only.
  - **Next step:** the Flutter upgrade change has to turn built-in Kotlin on, and check that its Flutter no longer applies KGP to plugins.
- **The editor's image-upload UI or mobile toolbar later becomes reachable,** for example if the app adopts the mobile toolbar.
  - Those features would then silently do nothing.
  - **Mitigation:** `VENDORED.md` lists the stubs so they are reverted, or the plugins re-added, at that point.
- **A larger vendored patch** makes re-vendoring a newer `appflowy_editor` more work.
  - **Mitigation:** `VENDORED.md` lists every touched file and the reason.
- **Release signing and output are unaffected,** but the APK shrinks because Tika is removed. The release workflow renames the APK by path, which does not change.

## Migration Plan

1. Build and run every suite locally.
2. Merge to `main`; CI runs the Android Patrol job.
3. The next tagged release uses the new build.
4. **Rollback:** revert the commit. Nothing persistent (data, schema, settings) is involved.

## Open Questions

- **Whether `android.newDsl=false` can also go.** Answer it when Flutter itself is upgraded; it does not affect this change's tasks.
