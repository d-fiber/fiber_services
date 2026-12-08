#include "daemon/parts/battery/battery_state.h"

#include <cstdint>

namespace daemon_plugin {
namespace {
constexpr BYTE kAcLineOffline = 0;
constexpr BYTE kAcLineOnline = 1;
constexpr BYTE kBatteryFlagCharging = 8;
constexpr BYTE kBatteryFlagNoBattery = 128;
constexpr BYTE kBatteryFlagUnknown = 255;
constexpr BYTE kBatteryPercentUnknown = 255;
constexpr BYTE kBatteryPercentFull = 100;
constexpr BYTE kBatterySaverOn = 1;
}

BatteryMessage BatteryFromPowerStatus(const SYSTEM_POWER_STATUS& status,
                                      bool is_energy_saver_on) {
  const bool is_power_saving =
      status.SystemStatusFlag == kBatterySaverOn || is_energy_saver_on;
  if (status.BatteryFlag != kBatteryFlagUnknown &&
      (status.BatteryFlag & kBatteryFlagNoBattery) != 0) {
    return BatteryMessage(nullptr, BatteryStateMessage::kNoBattery,
                          is_power_saving);
  }

  BatteryStateMessage state = BatteryStateMessage::kUnknown;
  if (status.BatteryFlag == kBatteryFlagUnknown) {
    state = BatteryStateMessage::kUnknown;
  } else if ((status.BatteryFlag & kBatteryFlagCharging) != 0) {
    state = BatteryStateMessage::kCharging;
  } else if (status.ACLineStatus == kAcLineOnline) {
    state = status.BatteryLifePercent < kBatteryPercentFull
                ? BatteryStateMessage::kNotCharging
                : BatteryStateMessage::kFull;
  } else if (status.ACLineStatus == kAcLineOffline) {
    state = BatteryStateMessage::kDischarging;
  }

  if (status.BatteryLifePercent == kBatteryPercentUnknown) {
    return BatteryMessage(nullptr, state, is_power_saving);
  }
  const int64_t level =
      status.BatteryLifePercent > 100 ? 100 : status.BatteryLifePercent;
  return BatteryMessage(&level, state, is_power_saving);
}

BatteryMessage ReadBattery(bool is_energy_saver_on) {
  SYSTEM_POWER_STATUS status{};
  if (!GetSystemPowerStatus(&status)) {
    return BatteryMessage(nullptr, BatteryStateMessage::kUnknown,
                          is_energy_saver_on);
  }
  return BatteryFromPowerStatus(status, is_energy_saver_on);
}
}
