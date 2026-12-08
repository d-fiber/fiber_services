#include "daemon/parts/window/window_bridge.h"

namespace daemon_plugin {
WindowBridge::WindowBridge(flutter::BinaryMessenger* messenger,
                           WindowMessageHub& hub)
    : hub_(hub), notifier_(messenger) {}

WindowBridge::~WindowBridge() {
  Listen(false);
}

daemon_window::ErrorOr<std::optional<WindowMessage>>
WindowBridge::Read() {
  return ReadWindow(hub_.Window());
}

daemon_window::ErrorOr<std::optional<WindowMessage>> WindowBridge::Listen(
    bool is_listening) {
  if (is_listening == notifier_.is_active()) {
    return notifier_.snapshot();
  }
  if (is_listening) {
    Start();
  } else {
    Stop();
  }
  return notifier_.snapshot();
}

void WindowBridge::Start() {
  subscription_ = hub_.Subscribe([this](UINT message, WPARAM, LPARAM) {
    return HandleWindowMessage(message);
  });
  window_ = hub_.Window();
  notifier_.Start(ReadWindow(window_));
}

void WindowBridge::Stop() {
  if (subscription_) {
    hub_.Unsubscribe(*subscription_);
    subscription_.reset();
  }
  window_ = nullptr;
  notifier_.Stop();
}

std::optional<LRESULT> WindowBridge::HandleWindowMessage(UINT message) {
  switch (message) {
    case WM_MOVE:
    case WM_SIZE:
    case WM_WINDOWPOSCHANGED:
    case WM_STYLECHANGED:
    case WM_DPICHANGED:
    case WM_DISPLAYCHANGE:
      if (const std::optional<WindowMessage> window = ReadWindow(window_)) {
        notifier_.Send(*window);
      }
      return std::nullopt;
    default:
      return std::nullopt;
  }
}
}
