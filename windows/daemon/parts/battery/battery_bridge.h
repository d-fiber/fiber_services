#ifndef FLUTTER_PLUGIN_DAEMON_BATTERY_BRIDGE_H_
#define FLUTTER_PLUGIN_DAEMON_BATTERY_BRIDGE_H_

#include "daemon/parts/battery/battery_state.h"
#include "daemon/core/window_message_hub.h"

#include "daemon/core/change_notifier.h"

#include <optional>
#include <vector>

namespace daemon_plugin {
class BatteryBridge : public daemon_battery::BatteryHostApi {
 public:
  BatteryBridge(flutter::BinaryMessenger* messenger, WindowMessageHub& hub);

  ~BatteryBridge() override;

  BatteryBridge(const BatteryBridge&) = delete;
  BatteryBridge& operator=(const BatteryBridge&) = delete;

  daemon_battery::ErrorOr<BatteryMessage> Read() override;
  daemon_battery::ErrorOr<std::optional<BatteryMessage>> Listen(
      bool is_listening) override;

 private:
  void Start();
  void Stop();

  void Watch();
  void Unwatch();

  std::optional<LRESULT> HandleWindowMessage(UINT message,
                                             WPARAM wparam,
                                             LPARAM lparam);

  WindowMessageHub& hub_;
  ChangeNotifier<daemon_battery::BatteryFlutterApi, BatteryMessage>
      notifier_;
  std::optional<int> subscription_;
  HWND window_ = nullptr;
  std::vector<HPOWERNOTIFY> power_notifications_;
  bool is_energy_saver_on_ = false;
};
}

#endif
