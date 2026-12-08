#ifndef FLUTTER_PLUGIN_DAEMON_REGION_BRIDGE_H_
#define FLUTTER_PLUGIN_DAEMON_REGION_BRIDGE_H_

#include <glib.h>

#include "daemon/bridge/region.g.h"
#include "daemon/core/part.h"

extern const DaemonPart daemon_region_part;

gchar* daemon_time_zone_from_path(const gchar* path);

#endif
