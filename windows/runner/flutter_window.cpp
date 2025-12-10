#include "flutter_window.h"
#include <windows.h>

#include <optional>

#include "flutter/generated_plugin_registrant.h"
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

namespace {

std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> g_perf_channel;

double FileTimeToMilliseconds(const FILETIME& ft) {
  ULARGE_INTEGER li;
  li.LowPart = ft.dwLowDateTime;
  li.HighPart = ft.dwHighDateTime;
  // FILETIME is in 100-nanosecond units → convert to ms.
  return static_cast<double>(li.QuadPart) / 10000.0;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  // 🔽🔽🔽 ADD THIS BLOCK 🔽🔽🔽

  // Set up a MethodChannel for perf metrics ("perf_metrics" matches Dart).
  auto messenger = flutter_controller_->engine()->messenger();
  g_perf_channel = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger,
      "perf_metrics",
      &flutter::StandardMethodCodec::GetInstance());

  g_perf_channel->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() == "getCpuTimes") {
          FILETIME creationTime;
          FILETIME exitTime;
          FILETIME kernelTime;
          FILETIME userTime;

          if (!GetProcessTimes(
                  GetCurrentProcess(),
                  &creationTime,
                  &exitTime,
                  &kernelTime,
                  &userTime)) {
            result->Error("CPU_ERROR", "GetProcessTimes failed");
            return;
          }

          const double userMs = FileTimeToMilliseconds(userTime);
          const double systemMs = FileTimeToMilliseconds(kernelTime);

          flutter::EncodableMap reply;
          reply[flutter::EncodableValue("userMs")] =
              flutter::EncodableValue(userMs);
          reply[flutter::EncodableValue("systemMs")] =
              flutter::EncodableValue(systemMs);

          result->Success(flutter::EncodableValue(reply));
        } else {
          result->NotImplemented();
        }
      });

  // 🔼🔼🔼 END ADDED BLOCK 🔼🔼🔼

  return true;
}

void FlutterWindow::OnDestroy() {
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
