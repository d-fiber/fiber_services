#ifndef FLUTTER_PLUGIN_DAEMON_WINDOW_MESSAGE_HUB_H_
#define FLUTTER_PLUGIN_DAEMON_WINDOW_MESSAGE_HUB_H_

#include <winsock2.h>
#include <windows.h>

#include <flutter/plugin_registrar_windows.h>

#include <functional>
#include <map>
#include <optional>

namespace daemon_plugin {
class WindowMessageHub {
 public:
  using Handler =
      std::function<std::optional<LRESULT>(UINT message,
                                           WPARAM wparam,
                                           LPARAM lparam)>;

  explicit WindowMessageHub(flutter::PluginRegistrarWindows* registrar);

  ~WindowMessageHub();

  WindowMessageHub(const WindowMessageHub&) = delete;
  WindowMessageHub& operator=(const WindowMessageHub&) = delete;

  HWND Window() const;

  int Subscribe(Handler handler);

  void Unsubscribe(int subscription);

 private:
  HWND FindTopLevelWindow() const;

  void RegisterDelegate();
  void UnregisterDelegate();

  std::optional<LRESULT> Dispatch(UINT message, WPARAM wparam, LPARAM lparam);

  flutter::PluginRegistrarWindows* registrar_;

  std::optional<int> delegate_;

  HWND window_ = nullptr;

  int next_subscription_ = 0;

  std::map<int, Handler> handlers_;
};
}

#endif
