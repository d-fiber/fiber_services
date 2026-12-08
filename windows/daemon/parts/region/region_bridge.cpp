#include "daemon/parts/region/region_bridge.h"

namespace daemon_plugin {
RegionBridge::RegionBridge(flutter::BinaryMessenger* messenger,
                           WindowMessageHub& hub)
    : hub_(hub), notifier_(messenger) {}

RegionBridge::~RegionBridge() {
  Listen(false);
}

daemon_region::ErrorOr<RegionMessage> RegionBridge::Read() {
  return ReadRegion();
}

daemon_region::ErrorOr<std::optional<RegionMessage>> RegionBridge::Listen(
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

void RegionBridge::Start() {
  subscription_ = hub_.Subscribe([this](UINT message, WPARAM, LPARAM) {
    return HandleWindowMessage(message);
  });
  notifier_.Start(ReadRegion());
}

void RegionBridge::Stop() {
  if (subscription_) {
    hub_.Unsubscribe(*subscription_);
    subscription_.reset();
  }
  notifier_.Stop();
}

std::optional<LRESULT> RegionBridge::HandleWindowMessage(UINT message) {
  switch (message) {
    case WM_TIMECHANGE:
    case WM_SETTINGCHANGE:
      notifier_.Send(ReadRegion());
      return std::nullopt;
    default:
      return std::nullopt;
  }
}
}
