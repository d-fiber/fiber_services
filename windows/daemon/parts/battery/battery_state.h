#ifndef FLUTTER_PLUGIN_DAEMON_BATTERY_STATE_H_
#define FLUTTER_PLUGIN_DAEMON_BATTERY_STATE_H_

#include <winsock2.h>
#include <windows.h>

#include "daemon/bridge/battery.g.h"

namespace daemon_plugin {
using daemon_battery::BatteryMessage;
using daemon_battery::BatteryStateMessage;

BatteryMessage BatteryFromPowerStatus(const SYSTEM_POWER_STATUS& status,
                                      bool is_energy_saver_on = false);

BatteryMessage ReadBattery(bool is_energy_saver_on = false);
}

#endif
