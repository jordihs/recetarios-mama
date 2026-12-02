# Vendored: appflowy_editor 6.2.0 (patched)

Copy of [appflowy_editor 6.2.0](https://pub.dev/packages/appflowy_editor)
(`lib/`, `assets/`, `pubspec.yaml`, `LICENSE` only — docs/example/test
stripped), wired in through `dependency_overrides` in `frontend/pubspec.yaml`.

## Why

- The published 6.2.0 does not compile against this project's Flutter SDK
  (3.44): `DeltaTextInputService` misses the `TextInputClient.onFocusReceived`
  member introduced by the newer SDK. No published release or upstream commit
  fixes it as of 2026-06-12 (feature 003, research R3 risk).
- Its plugins `device_info_plus`, `file_picker` and `keyboard_height_plugin`
  apply the Kotlin Gradle Plugin themselves, which newer Flutter refuses to
  build (OpenSpec change `upgrade-android-toolchain`, 2026-12-02). The editor
  uses them only in features the app does not use, so they were removed.

## Local patches (the only deltas from upstream)

1. `lib/src/editor/editor_component/service/ime/delta_input_service.dart`:

   ```dart
   @override
   bool onFocusReceived() => false;
   ```

2. `pubspec.yaml`: the `device_info_plus`, `file_picker` and
   `keyboard_height_plugin` dependencies are removed.

3. `lib/src/editor/toolbar/mobile/utils/keyboard_height_observer.dart`: a stub
   without plugins. Same public members; the keyboard height is always 0 and
   no platform event reaches the listeners.
   - **Safe because:** only `MobileToolbarV2` creates the observer, and the app
     never builds the mobile toolbar, so the height the editor reads
     (`currentKeyboardHeight`) was already always 0.

4. `lib/src/editor/util/file_picker/file_picker_service.dart`: local
   `FileType`, `FilePickerStatus` and `PlatformFile` instead of the
   `file_picker` types. `file_picker_impl.dart`: every method returns `null`
   ("nothing picked"). `image_upload_widget.dart` imports the local types.
   - **Safe because:** the picker is used only by the editor's own image
     upload widget. The app replaces the image block
     (`_LocalImageBlockComponentBuilder` in `lib/widgets/markdown_editor.dart`)
     and picks images through `PlatformServices.pickFileBytes`.

**Revisit patches 2–4** if the app starts using the editor's mobile toolbar or
its built-in image upload: those features would silently do nothing.

## Removal condition

Delete this directory and the `dependency_overrides` entry when an
appflowy_editor release compiles against the project's Flutter SDK and its
Android plugins no longer apply the Kotlin Gradle Plugin themselves (or the app
switches on AGP built-in Kotlin without them breaking the build).
