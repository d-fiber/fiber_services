#ifndef FLUTTER_PLUGIN_DAEMON_BATTERY_BRIDGE_H_
#define FLUTTER_PLUGIN_DAEMON_BATTERY_BRIDGE_H_

#include <glib.h>

#include "daemon/bridge/battery.g.h"
#include "daemon/core/part.h"

extern const DaemonPart daemon_battery_part;

DaemonBatteryBatteryStateMessage daemon_battery_state_from_upower(
    gboolean is_present,
    guint32 upower_state);

int64_t daemon_battery_level_from_percentage(gdouble percentage);

#endif
