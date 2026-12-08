#ifndef FLUTTER_PLUGIN_DAEMON_WINDOW_BRIDGE_H_
#define FLUTTER_PLUGIN_DAEMON_WINDOW_BRIDGE_H_

#include "daemon/parts/window/window_state.h"
#include "daemon/core/window_message_hub.h"

#include "daemon/core/change_notifier.h"

#include <optional>

namespace daemon_plugin {
class WindowBridge : public daemon_window::WindowHostApi {
 public:
  WindowBridge(flutter::BinaryMessenger* messenger, WindowMessageHub& hub);

  ~WindowBridge() override;

  WindowBridge(const WindowBridge&) = delete;
  WindowBridge& operator=(const WindowBridge&) = delete;

  daemon_window::ErrorOr<std::optional<WindowMessage>> Read() override;
  daemon_window::ErrorOr<std::optional<WindowMessage>> Listen(
      bool is_listening) override;

 private:
  void Start();
  void Stop();

  std::optional<LRESULT> HandleWindowMessage(UINT message);

  WindowMessageHub& hub_;
  ChangeNotifier<daemon_window::WindowFlutterApi, WindowMessage>
      notifier_;
  std::optional<int> subscription_;
  HWND window_ = nullptr;
};
}

#endif
