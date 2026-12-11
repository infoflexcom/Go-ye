#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter_windows.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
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
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);

  // Phase 5.4: fit the window to the screen it is opening on.
  //
  // The default 1280x720 was chosen against a large monitor. `Win32Window::Create`
  // applies the DPI scale to these numbers, so on a 1366x768 laptop at 125% (very
  // common on cheap Windows laptops, and the display setting many users never
  // touch) the window is asked to be 1600x900 logical pixels — larger than the
  // screen. Windows then places it partly off-screen with the bottom-right corner
  // — where the sign-out and window buttons sit — unreachable.
  //
  // The fix asks the monitor for its work area and shrinks to fit, leaving room for
  // the title bar. It is done here rather than in Dart because the window is
  // created before Dart runs, so a Flutter-side fix would let the user see the
  // broken size first.
  if (HMONITOR monitor = MonitorFromPoint({0, 0}, MONITOR_DEFAULTTOPRIMARY)) {
    MONITORINFO info{};
    info.cbSize = sizeof(info);
    if (GetMonitorInfo(monitor, &info)) {
      // FlutterDesktopGetDpiForMonitor returns an unsigned DPI, 96 at 100%.
      // Everything below is compared with Win32Window::Size/Point, whose fields
      // are `unsigned int`. Using doubles forced MSVC's C4244/C4018 warnings, and
      // this project treats warnings as errors — the build failed on the very
      // file that was supposed to make the window fit.
      const double scale = static_cast<double>(FlutterDesktopGetDpiForMonitor(monitor)) / 96.0;
      // Work area excludes the taskbar; divide by the scale to get the logical
      // size the window should ask for.
      const auto work_width = static_cast<unsigned int>(info.rcWork.right - info.rcWork.left);
      const auto work_height = static_cast<unsigned int>(info.rcWork.bottom - info.rcWork.top);
      // Clamped before the cast: converting a negative double to unsigned is
      // undefined, and subtracting a margin from a small value wraps around. A
      // virtual or misreported monitor is exactly where that would happen.
      const auto to_logical = [scale](int pixels, int margin) -> unsigned int {
        const double logical = static_cast<double>(pixels) / scale - margin;
        return logical > 0.0 ? static_cast<unsigned int>(logical) : 0u;
      };
      const double logical_width = static_cast<double>(work_width) / scale;
      const double logical_height = static_cast<double>(work_height) / scale;
      // 20 and 40 px leave room for the frame and title bar.
      const unsigned int max_width = to_logical(work_width, 20);
      const unsigned int max_height = to_logical(work_height, 40);
      // The >640/>480 guards keep a tiny or virtual monitor from producing a
      // window too small to contain the shell, which would fail layout assertions.
      if (size.width > max_width && max_width > 640u) size.width = max_width;
      if (size.height > max_height && max_height > 480u) size.height = max_height;
      // ...and centre it, so a fitted window does not hang off the right edge.
      const auto centred = [scale](double available, unsigned int used) -> unsigned int {
        const double offset = (available - static_cast<double>(used) * scale) / 2.0 / scale;
        return offset > 0.0 ? static_cast<unsigned int>(offset) : 0u;
      };
      origin.x = centred(logical_width, size.width);
      origin.y = centred(logical_height, size.height);
    }
  }

  if (!window.Create(L"Go-Ye", origin, size)) {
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
