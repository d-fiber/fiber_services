#include "daemon/lifecycle/lifecycle_bridge.h"

#include <utility>

namespace daemon_plugin {
LifecycleBridge::LifecycleBridge(std::function<void()> on_reset)
    : on_reset_(std::move(on_reset)) {}

std::optional<daemon_lifecycle::FlutterError> LifecycleBridge::Reset() {
  if (on_reset_) {
    on_reset_();
  }
  return std::nullopt;
}
}
