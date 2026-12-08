#include "daemon/parts/battery/battery_bridge.h"

#include <cstring>

namespace daemon_plugin {
namespace {
constexpr GUID kBatteryPercentageRemaining = {
    0xa7ad8041, 0xb45a, 0x4cae,
    {0x87, 0xa3, 0xee, 0xcb, 0xb4, 0x68, 0xa9, 0xe1}};

constexpr GUID kAcDcPowerSource = {
    0x5d3e9a59, 0xe9d5, 0x4b00,
    {0xa6, 0xbd, 0xff, 0x34, 0xff, 0x51, 0x65, 0x48}};

constexpr GUID kPowerSavingStatus = {
    0xe00958c0, 0xc213, 0x4ace,
    {0xac, 0x77, 0xfe, 0xcc, 0xed, 0x2e, 0xee, 0xa5}};

constexpr GUID kEnergySaverStatus = {
    0x550e8400, 0xe29b, 0x41d4,
    {0xa7, 0x16, 0x44, 0x66, 0x55, 0x44, 0x00, 0x00}};

constexpr const GUID* kPowerSettings[] = {
    &kBatteryPercentageRemaining, &kAcDcPowerSource, &kPowerSavingStatus,
    &kEnergySaverStatus};

std::optional<bool> EnergySaverOf(LPARAM lparam) {
  const auto* setting = reinterpret_cast<const POWERBROADCAST_SETTING*>(lparam);
  if (setting == nullptr || setting->PowerSetting != kEnergySaverStatus ||
      setting->DataLength < sizeof(DWORD)) {
    return std::nullopt;
  }
  DWORD status = 0;
  memcpy(&status, setting->Data, sizeof(status));
  return status != 0;
}
}

BatteryBridge::BatteryBridge(flutter::BinaryMessenger* messenger,
                             WindowMessageHub& hub)
    : hub_(hub), notifier_(messenger) {}

BatteryBridge::~BatteryBridge() {
  Listen(false);
}

daemon_battery::ErrorOr<BatteryMessage> BatteryBridge::Read() {
  return ReadBattery(is_energy_saver_on_);
}

daemon_battery::ErrorOr<std::optional<BatteryMessage>> BatteryBridge::Listen(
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

void BatteryBridge::Start() {
  subscription_ =
      hub_.Subscribe([this](UINT message, WPARAM wparam, LPARAM lparam) {
        return HandleWindowMessage(message, wparam, lparam);
      });
  window_ = hub_.Window();
  Watch();
  notifier_.Start(ReadBattery(is_energy_saver_on_));
}

void BatteryBridge::Stop() {
  Unwatch();
  if (subscription_) {
    hub_.Unsubscribe(*subscription_);
    subscription_.reset();
  }
  window_ = nullptr;
  is_energy_saver_on_ = false;
  notifier_.Stop();
}

void BatteryBridge::Watch() {
  if (window_ == nullptr) {
    return;
  }
  for (const GUID* setting : kPowerSettings) {
    const HPOWERNOTIFY notification = RegisterPowerSettingNotification(
        window_, setting, DEVICE_NOTIFY_WINDOW_HANDLE);
    if (notification != nullptr) {
      power_notifications_.push_back(notification);
    }
  }
}

void BatteryBridge::Unwatch() {
  for (const HPOWERNOTIFY notification : power_notifications_) {
    UnregisterPowerSettingNotification(notification);
  }
  power_notifications_.clear();
}

std::optional<LRESULT> BatteryBridge::HandleWindowMessage(UINT message,
                                                          WPARAM wparam,
                                                          LPARAM lparam) {
  if (message != WM_POWERBROADCAST) {
    return std::nullopt;
  }
  if (wparam == PBT_POWERSETTINGCHANGE) {
    if (const std::optional<bool> is_on = EnergySaverOf(lparam)) {
      is_energy_saver_on_ = *is_on;
    }
  }
  notifier_.Send(ReadBattery(is_energy_saver_on_));
  return std::nullopt;
}
}
