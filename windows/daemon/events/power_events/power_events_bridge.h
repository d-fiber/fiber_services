#ifndef FLUTTER_PLUGIN_DAEMON_POWER_EVENTS_BRIDGE_H_
#define FLUTTER_PLUGIN_DAEMON_POWER_EVENTS_BRIDGE_H_

#include "daemon/core/window_message_hub.h"
#include "daemon/bridge/power_events.g.h"

#include <optional>

namespace daemon_plugin {
class PowerEventsBridge : public daemon_power_events::PowerEventsHostApi {
 public:
  PowerEventsBridge(flutter::BinaryMessenger* messenger,
                    WindowMessageHub& hub);

  ~PowerEventsBridge() override;

  PowerEventsBridge(const PowerEventsBridge&) = delete;
  PowerEventsBridge& operator=(const PowerEventsBridge&) = delete;

  std::optional<daemon_power_events::FlutterError> Listen(
      bool is_listening) override;

 private:
  void Start();
  void Stop();

  std::optional<LRESULT> HandleWindowMessage(UINT message, WPARAM wparam);

  WindowMessageHub& hub_;
  daemon_power_events::PowerEventsFlutterApi flutter_api_;
  std::optional<int> subscription_;
};
}

#endif
