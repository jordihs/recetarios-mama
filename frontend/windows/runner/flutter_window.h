#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>

#include <memory>
#include <string>
#include <vector>

#include "win32_window.h"

// |COPYDATASTRUCT::dwData| of a file handed over by a second launch (main.cpp).
constexpr ULONG_PTR kOpenFileMessage = 0x52454345;  // "RECE"

// A window that hosts the Flutter view, and receives the files the app is
// asked to open (app-platform: "Opening a file runs its import").
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

  // Queues |path| for Dart, which takes the queue over the `recetarios/open`
  // channel ("take") when it is ready and whenever it is told "pending".
  void QueueOpenedFile(const std::wstring& path);

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Files opened from the OS, as UTF-8, not yet taken by Dart.
  std::vector<std::string> pending_files_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> open_channel_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
