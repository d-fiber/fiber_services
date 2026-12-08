#include "daemon/parts/window/window_state.h"

namespace daemon_plugin {
namespace {
bool CoversMonitor(HWND window, const RECT& frame, DWORD style) {
  MONITORINFO monitor{};
  monitor.cbSize = sizeof(monitor);
  if (!GetMonitorInfoW(MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST),
                       &monitor)) {
    return false;
  }
  return IsFullscreenFrame(frame, monitor.rcMonitor, style);
}
}

bool IsFullscreenFrame(const RECT& frame, const RECT& monitor, DWORD style) {
  const bool has_caption = (style & WS_CAPTION) == WS_CAPTION;
  return !has_caption && frame.left <= monitor.left &&
         frame.top <= monitor.top && frame.right >= monitor.right &&
         frame.bottom >= monitor.bottom;
}

std::optional<WindowMessage> ReadWindow(HWND window) {
  if (window == nullptr || !IsWindow(window)) {
    return std::nullopt;
  }
  const bool is_maximized = IsZoomed(window) != FALSE;
  if (IsIconic(window) != FALSE) {
    return WindowMessage(is_maximized, false, true);
  }
  RECT frame{};
  if (!GetWindowRect(window, &frame)) {
    return std::nullopt;
  }
  const DWORD style = static_cast<DWORD>(GetWindowLongW(window, GWL_STYLE));
  return WindowMessage(is_maximized, CoversMonitor(window, frame, style),
                       false);
}
}
