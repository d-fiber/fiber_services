#ifndef FLUTTER_PLUGIN_DAEMON_WINDOW_STATE_H_
#define FLUTTER_PLUGIN_DAEMON_WINDOW_STATE_H_

#include <winsock2.h>
#include <windows.h>

#include <optional>

#include "daemon/bridge/window.g.h"

namespace daemon_plugin {
using daemon_window::WindowMessage;

bool IsFullscreenFrame(const RECT& frame, const RECT& monitor, DWORD style);

std::optional<WindowMessage> ReadWindow(HWND window);
}

#endif
