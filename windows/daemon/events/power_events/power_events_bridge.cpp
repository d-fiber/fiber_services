#include "daemon/events/power_events/power_events_bridge.h"

namespace daemon_plugin {
PowerEventsBridge::PowerEventsBridge(flutter::BinaryMessenger* messenger,
                                     WindowMessageHub& hub)
    : hub_(hub), flutter_api_(messenger) {}

PowerEventsBridge::~PowerEventsBridge() {
  Listen(false);
}

std::optional<daemon_power_events::FlutterError>
PowerEventsBridge::Listen(bool is_listening) {
  if (is_listening == subscription_.has_value()) {
    return std::nullopt;
  }
  if (is_listening) {
    Start();
  } else {
    Stop();
  }
  return std::nullopt;
}

void PowerEventsBridge::Start() {
  subscription_ =
      hub_.Subscribe([this](UINT message, WPARAM wparam, LPARAM) {
        return HandleWindowMessage(message, wparam);
      });
}

void PowerEventsBridge::Stop() {
  if (subscription_) {
    hub_.Unsubscribe(*subscription_);
    subscription_.reset();
  }
}

std::optional<LRESULT> PowerEventsBridge::HandleWindowMessage(UINT message,
                                                              WPARAM wparam) {
  switch (message) {
    case WM_POWERBROADCAST:
      if (wparam == PBT_APMRESUMEAUTOMATIC) {
        flutter_api_.Woke([] {}, [](const auto&) {});
      }
      return std::nullopt;
    default:
      return std::nullopt;
  }
}
}
