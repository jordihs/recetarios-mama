// LOCAL PATCH (see VENDORED.md): upstream listens to keyboard_height_plugin and
// reads the Android SDK version through device_info_plus. Both plugins apply the
// Kotlin Gradle Plugin themselves, which newer Flutter refuses to build. The app
// never builds the mobile toolbar (the only creator of [instance]), so the
// keyboard height it sees has always been 0; this stub keeps that behaviour and
// the public surface without any plugin.

typedef KeyboardHeightCallback = void Function(double height);

class KeyboardHeightObserver {
  static int androidSDKVersion = -1;

  KeyboardHeightObserver._();

  static final KeyboardHeightObserver instance = KeyboardHeightObserver._();
  static double currentKeyboardHeight = 0;

  final List<KeyboardHeightCallback> _listeners = [];

  void addListener(KeyboardHeightCallback listener) {
    _listeners.add(listener);
  }

  void removeListener(KeyboardHeightCallback listener) {
    _listeners.remove(listener);
  }

  void dispose() {
    _listeners.clear();
  }

  void notify(double height) {
    for (final listener in _listeners) {
      listener(height);
    }
  }
}
