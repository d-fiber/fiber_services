#ifndef FLUTTER_PLUGIN_DAEMON_REGION_BRIDGE_H_
#define FLUTTER_PLUGIN_DAEMON_REGION_BRIDGE_H_

#include "daemon/parts/region/region_state.h"
#include "daemon/core/window_message_hub.h"

#include "daemon/core/change_notifier.h"

#include <optional>

namespace daemon_plugin {
class RegionBridge : public daemon_region::RegionHostApi {
 public:
  RegionBridge(flutter::BinaryMessenger* messenger, WindowMessageHub& hub);

  ~RegionBridge() override;

  RegionBridge(const RegionBridge&) = delete;
  RegionBridge& operator=(const RegionBridge&) = delete;

  daemon_region::ErrorOr<RegionMessage> Read() override;
  daemon_region::ErrorOr<std::optional<RegionMessage>> Listen(
      bool is_listening) override;

 private:
  void Start();
  void Stop();

  std::optional<LRESULT> HandleWindowMessage(UINT message);

  WindowMessageHub& hub_;
  ChangeNotifier<daemon_region::RegionFlutterApi, RegionMessage>
      notifier_;
  std::optional<int> subscription_;
};
}

#endif
