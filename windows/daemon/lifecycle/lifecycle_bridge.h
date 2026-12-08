#ifndef FLUTTER_PLUGIN_DAEMON_LIFECYCLE_BRIDGE_H_
#define FLUTTER_PLUGIN_DAEMON_LIFECYCLE_BRIDGE_H_

#include "daemon/bridge/lifecycle.g.h"

#include <functional>
#include <optional>

namespace daemon_plugin {
class LifecycleBridge : public daemon_lifecycle::LifecycleHostApi {
 public:
  explicit LifecycleBridge(std::function<void()> on_reset);

  LifecycleBridge(const LifecycleBridge&) = delete;
  LifecycleBridge& operator=(const LifecycleBridge&) = delete;

  std::optional<daemon_lifecycle::FlutterError> Reset() override;

 private:
  std::function<void()> on_reset_;
};
}

#endif
