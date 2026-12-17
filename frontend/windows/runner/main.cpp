#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <string>

#include "flutter_window.h"
#include "utils.h"

namespace {

// The window class of win32_window.cpp (keep in sync).
constexpr wchar_t kAppWindowClass[] = L"RECETARIOS_MAMA_WINDOW";

// The first argument that isn't a flag: the file Explorer asks the app to
// open ("recetarios.exe" "%1"), or empty.
std::wstring FileArgument() {
  std::wstring file;
  int argc;
  wchar_t** argv = ::CommandLineToArgvW(::GetCommandLineW(), &argc);
  if (argv == nullptr) {
    return file;
  }
  for (int i = 1; i < argc; i++) {
    if (std::wstring(argv[i]).rfind(L"--", 0) != 0) {
      file = argv[i];
      break;
    }
  }
  ::LocalFree(argv);
  return file;
}

// Hands |file| (possibly empty) to the app that is already running and
// brings its window forward. Its window may not exist yet if it was started
// a moment ago, so it is looked for during up to 5 seconds.
void ForwardToRunningApp(const std::wstring& file) {
  HWND window = nullptr;
  for (int i = 0; i < 50 && window == nullptr; i++) {
    window = ::FindWindowW(kAppWindowClass, nullptr);
    if (window == nullptr) {
      ::Sleep(100);
    }
  }
  if (window == nullptr) {
    return;
  }
  if (!file.empty()) {
    COPYDATASTRUCT data{};
    data.dwData = kOpenFileMessage;
    data.cbData = static_cast<DWORD>((file.size() + 1) * sizeof(wchar_t));
    data.lpData = const_cast<wchar_t*>(file.c_str());
    DWORD_PTR ignored;
    ::SendMessageTimeoutW(window, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&data),
                          SMTO_ABORTIFHUNG, 5000, &ignored);
  }
  if (::IsIconic(window)) {
    ::ShowWindow(window, SW_RESTORE);
  }
  // Allowed: this launch is the foreground process (the user just opened a file).
  ::SetForegroundWindow(window);
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  const std::wstring file = FileArgument();

#ifdef NDEBUG
  // One running app per user: a second copy would open the same database
  // (app-platform: "One running app"). Release builds only, so a debug build
  // under development or test still runs while the installed app is open.
  // The handle is released when the process ends.
  ::CreateMutexW(nullptr, FALSE, L"Local\\RecetariosMama");
  if (::GetLastError() == ERROR_ALREADY_EXISTS) {
    ForwardToRunningApp(file);
    return EXIT_SUCCESS;
  }
#endif

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  window.QueueOpenedFile(file);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"recetarios", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
